#!/usr/bin/env python3
"""
write_judged.py: the judge's items for one morning become Events and News (BP app
docs/plans/watch-every-place, ticket 03; registry ADR-001 trust tiers, ADR-021 found events,
and the spec's Area rule, which amends ADR-019 and ADR-021's in-town rule).

The part of the morning job that needs no model: saved pages in, Events and News out, and
this is everything after the judge. Dry-run by default (ADR-009): prints what each item
becomes. Which writer wins on each fact of a listed Event is writer_wins.py's precedence table, applied here; the
plan sends a new Event whole and a listed one as its key and the columns that change, and public.apply_judged (the
newest supabase/migrations/*.sql that makes it) writes them as given: `--apply` calls it with this morning's writes over the
routine's key (SUPABASE_URL and a key in the environment: db.py), `--sql FILE`
writes the same call as SQL to run by hand. Besides its counts, it answers which items it added
(`added`: their places in the Events and News sent; every other Event was merged into one already
listed, every other News a repeat; BP app smooth-mornings 05), and morning.py save counts from that.

  python3 sources/scripts/write_judged.py judged.jsonl --existing existing.json [--sql out.sql]
  python3 sources/scripts/write_judged.py judged.jsonl --existing db --apply
  python3 sources/scripts/write_judged.py --selftest

THE JUDGED ITEM: the contract the judge (ticket 05) produces, one JSON object per line.
  kind         "event" | "news"
  title        the event's own name, the way a neighbour would say it (.claude/skills/title-and-place)
  start        ISO 8601 with offset ("2026-10-24T16:00:00-05:00"), or a date ("2026-11-09")
               when all_day. Required for an event; optional for news (the day it is about). Either of
               Chicago's offsets keeps the clock as written (BP app watch-every-place 43)
  end          optional, the same form; a run over days, timed or all day, gives its last day
               alone ("2026-10-25"), and lasts until the midnight after it. A News with none takes it from
               a dated phrase or a holiday in its title or blurb ("through Nov 29"; news_end), and the Town feed shows
               it until then, up to 30 days (BP app town-feed 49)
  shows_from   news, optional: the day a calendar's closing goes up, a week before its day. read_events.py sets
               it (BP app town-feed 50); a judge never does. With none, a News goes up as it's written
  all_day      true | false (default false)
  place        the venue's name ("Clemens Stadium"), an address only when nothing names the place,
               "Online" for a webinar; "" if not said (.claude/skills/title-and-place)
  town         the town it happens in ("St. Joseph", "Collegeville", "St. Cloud")
  area         "town" (St. Joseph's ZIP codes) | "campus" (any CSB/SJU event, Collegeville and
               athletics included) | "game" (a high school game played within 20 miles of St.
               Joseph; one with no team of ours in it is skipped: event_of, FROM_AWAY) | "announced" (posted by a St. Joseph source: the City, its schools and
               colleges, or an approved place, wherever it happens; Jesse, 2026-10-14) |
               "outside" (anything else; skipped) | "area" (a news outlet's story from another town within
               the town file's area_miles, or about an area that holds the Town: Area news, BP app area-news 02)
  source_name  the registry entry's name ("Milk & Honey Ciders")
  source_url   a link a person can open: the event's own page when it has one, else the page read
  source_uid   the source's own id for it when it has one (an iCal UID, the City's EID)
  trust        "official": the city, county, 511, the schools, the colleges, a place's own
               site or own social page | "secondhand": anyone else (Newsleaders, a town group).
               The registry's word for secondhand, "squishy", works too; mentions store that.
  size         events: "everyday" | "notable" | "big" (sources/CONTEXT.md, Event size); when
               unsure, the smaller size. Anything else is sized everyday and named.
  signup_by    events, optional: the date sign-ups or tickets close
  closed       events, optional: true when nobody can still go (sign-ups or tickets closed, sold
               out, registration full, members or invitation only)
  interest     one id from Interests.all (BlockParty/Backend/Interests.swift), or null when none
               fits (a council meeting, a road closure); News matches neighbours by it (town-feed 35)
  category     news: "announcement" (default) | "road" | "school" | "campus" | "business"
  blurb        one line; an Event's says what it is and what to expect, never its date, time, place or price
  price        events, optional: what it costs, as words ("Free", "$10 at the door"); the Event page's own line
               (BP app inside-cards 14)
  ages         events, optional: who it's for by age, only when the page says it ("21+", "ages 10 and up",
               "ages 6 to 14"); never for "all ages" or a guess. Shown like a LEGO box's "18+" (BP app inside-cards 30)
  gender       events, optional: "women" or "men", only when the page says the Event is for them; never a game, a
               kids' group, a shop's sale or a guess. Lifts it in that gender's Town feed, no words on the card (BP app
               town-feed 52)
  game         events, optional: a game between two teams, {"sport": "Girls Soccer", "teams": ["Sartell",
               "St. Cloud"]}, the host's team first, as neighbours say them (read_events.py, the league's
               games). CSB and SJU Athletics games need none: the writer reads them off the title.
  teams        an outlet's game story, optional: the school teams it names (["Sartell", "Tech"]). With a team that has
               a page in the app (teams.local) it goes up at once with their ids in `team_ids`, and the Town feed
               shows it to their followers at any level (BP app area-news 05)
  politics     an outlet's news, optional: true for local politics, who runs, who wins or a ballot question; it shows on
               the Community tab alone (BP app friends 34)
  followers_only events, optional: true when only people following its activity or school see it (a JV
               game, an away game, a banquet; read_events.py's Bound reader, BP app school-activities 03)
  activity_team, activity_name
               events, optional: the school's team id and its activity as Bound names it ("apollo",
               "Choir"), so an Event that isn't a game lands on its activity's row
  meet_teams   events, optional: a meet's schools read here, the host's too (["sartell", "tech"]), so each one's
               followers see it (read_events.games, BP app town-feed 95)
  source_words events, optional: what its source's own listing says, as social.listing's "words.cover"
               fingerprints (a Facebook event's words and cover; morning.py's made_with adds it). Kept on the Event, so
               a re-read knows when the host changed them (BP app watch-every-place 24)
  words        events, optional: the host's own words the item was read from (a Facebook event's When line and About, or a post's text;
               morning.py adds them from pages.json). A move to a place they don't name is held (unsaid_move)

THE CANCELLED LINE: a listing its own host marked cancelled (a Facebook event, social.py) is never judged:
  {"kind": "cancelled", "source_name": "Sunny Mary Meadow", "source_url": "https://www.facebook.com/events/1107906461871802/"}
  Every listed Event that host listed at that Facebook event, read nowhere else this time, is called off.

THE SCHEDULE LINE: a reader that has some sources' whole schedules adds one more line, only on a
morning every one of those sources was read (read_events.py, the league's high school games):
  {"kind": "schedule", "uid_prefix": "mshsl:", "from": "2026-10-15", "through": "2026-11-12",
   "sources": ["Sartell High School", ...]}
  A found event listed from one of those sources, with an id starting uid_prefix and a date from
  `from` to `through`, that no item this morning matches has been called off.

THE CATALOG LINE: a reader that has a host's whole list of programs adds one more line (read_events.py, the City's Rec1):
  {"kind": "catalog", "uid_prefix": "rec1:", "source_name": "City of St. Joseph", "uids": ["rec1:4585177", ...]}
  A listed Event of that source with an id starting uid_prefix and not among `uids` left the list, as the City's programs
  do once their sign-ups are over: nobody can sign up, so it leaves the Town feed (Sign-ups, below).

THE RULES
  Place (Jesse, 2026-10-16): every event row carries place_entry_id, the registry entry it happens
    at, so its card shows that place's photo or logo: the place line matched to a name, `aka`,
    `venues` or address (where.py), else the entry that posted it. A place line the
    registry doesn't know is named in the summary.
  Wording: every title and place is tidied (tidy_title, tidy_place) to the title-and-place
    skill's rules before anything else, so a card reads the same whichever source found it.
  Event or News: an Event becomes a found event in public.club_events; News goes to
    public.board_items, the town board's store, with a publish time.
  Goes live: every kept item is written on its first mention, official or secondhand (Jesse, 2026-10-26: "only hold
    back if its the exact same"); the only thing kept out is a repeat. News is `published`. A new Event is `pending` with
    no `review_reason`: it waits for its check, and event_check.py puts it live when two helpers agree (Jesse,
    2026-12-31, BP app watch-every-place 92: "a thorough check before they are posted").
  News repeats, decided here before anything is sent (BP app codebase-health-2 04): one News is one
    link (smooth-mornings 05). News from the same source with the same link of its own (a post's
    address, a feed item's link; own_link) as a published News of the last 7 days is a repeat
    however its title is worded. This morning's News from one post fold into the first one, whose
    blurb names the others ("Also: ..."). Links compare without tracking, a trailing slash, or
    Facebook's and Instagram's m. (clean_link). A site's home page or a page the registry or the social watch reads is no link
    of its own, since every News read from it shares it. And News from the same place in the last
    7 days (as long as the Town feed shows it) with much the same title (one title's words all in
    the other's, or two shared words at least and two thirds of the shorter title's; a plural or
    "pre-" is the same word; the place's own name, weekdays, free and new not counted) is a repeat
    and is not added (repeat_of). The title rule also reads the place's News of the last 14 days, whatever their status,
    so a take-out stands and a weekly repost just past the Town feed's 7 days is still a repeat (BP app backlog 56). What the word rules leave, two helpers (the routine's Sonnet) each read beside its place's News (whatever their
    status) and Events from the last 14 days (told, sources/models/repeat.md), and a News both call the same story
    as a row under it (same_story_both: Two-checks, rule `both`; BP app area-news 07) is a repeat too: another wording, an update to a story still showing, or an Event already there (BP app
    smooth-mornings 16; questions() lays out the questions and morning.py saves them, check_repeats.py is its eval).
    The other way round, a new Event is asked beside its host's live News sharing half its title words (news_told): the
    same sale or sign-up keeps the one that says more, and the other comes out, the Event left out or the News
    archived (hide_news; BP app backlog 79, check_same_event.py on its fixture).
  Merging: same place (or two names for one registry place), start within an hour (all-day ones: a day apart; one with no time: the
    same day), shared title words = one
    Event; a hyphen inside a word doesn't count ("Boo-tique" is "Bootique"). Shared means
    one title's words all sit inside the other's, with the same team words (JV, varsity,
    girls...); a source's own two ids are always two events. With no place on either, the
    same date and start time to the minute and shared title words are one Event (Jesse,
    2026-10-19: the City's calendar feed and its web page both listed six meetings, no place). With no place on one, one
    host's listings at the very same start under shared title words are one Event too. Checked against the events
    already in the list and this morning's items; every mention is kept (event_mentions) and
    counts toward the two-mention rule. A pair short of that stays two events, and one on the
    same day at the same place or under the same title is named for Jesse to settle: a
    duplicate stays visible, a wrong merge hides a real event (ADR-021). One source's own two ids
    join only when posted twice (the very same listing) or listed twice (listed_twice: one host, one
    start, one place, one name inside the other, in the Town feed).
  Two hosts (BP app smooth-mornings 08, two_hosts): copies from two hosts on the same day are one
    Event when they are at one place (a registry place both lines name, an address naming the
    shops in its building, or a spot the registry doesn't know on the host's own grounds, where
    only the very same name counts), their names match once filler and the other host's name are
    out, and their times agree (an all-day copy agrees with a timed one). A copy joins that way
    only when it matches every copy already in the Event (joins). The same day, a place both lines name and the time, with names
    sharing only a word, are named for Jesse ("kept apart", the morning report's "Maybe the same"), and both stay.
  Its host takes it over (host_listing; Jesse, 2026-12-30): an Event listed first from someone else's list (the diocese's
    paper) takes its host's name, link and id once that host's own calendar lists it at the host's own place. The first
    listing stays its Mention. Never a game, whose host is a team, and never over another official listing.
  One Facebook event (one_facebook_event): the same host's same event number on the same day, at agreeing times, is one
    Event whatever its titles.
  One show (same_show, BP app loopholes 21): two runs over days that overlap, at one place, one name inside the other,
    neither a game, are one Event whoever lists it and whatever day its id carries. A read joined that way is only a
    Mention: the listed Event keeps its first day, words and status, so a show's copy taken out stays out.
  A show's nights (its_nights, BP app watch-every-place 80): once every day of a run with no time has its night with a
    time, the bare days read again are only the first night's Mention. The first night takes the run's row, as any copy with
    a time does. The same host, place and audience, and never a neighbour's own post.
  A wrong time (WRONG_TIMES, BP app backlog 39): a start its own source sends wrong, listed in the town file's wrong_times
    with the page that says the right one, is swapped as it is read, so every re-read and every merge has the right time.
    Another start or day than the one listed is the source's news, and lands.
  Not a move (back_home, BP app watch-every-place 45): a page's re-read that only falls back to its poster's own place
    leaves a listed Event where it is, and the summary says so.
  A move its source's words name (unsaid_move, BP app backlog 52): a re-read that moves a listed Event lands only when its
    new place is in its source's own words (`words`), or its source is that place's own host. Else the old place stays,
    the read is a Mention, and out["checks"] gets a [check] line naming both places and the source for the source judge.
  Which copy is kept: an event already listed stays the Event and every new copy is its Mention.
    Among new copies, the official one, then its place's own host's (not a town calendar's), then
    a timed one, then one with a place; kept all day, it takes the time another copy gives that day.
  Filled in (Jesse, 2026-10-27): a listed event with no time takes the time another source gives
    it later, keeping its own source, uid and title; a mention with no time joins a shown, timed
    listing before a hidden copy, and leaves its time alone (Jesse, 2026-11-06).
  Re-read: an item with the same source and uid (its own, or "page:<start>:<title words>" when
    the source has none) updates its event instead of adding it twice. A host's Facebook event, the only date
    its link gives this time, is known by the event's number ("fb:<n>"), so a new date or time moves its Event
    rather than adding a second (BP app watch-every-place 24); one event page listing several dates keeps a
    "page:" id per date. A Bound id is one game on every school's calendar in it: known by the id alone, so another
    school's copy updates the listed Event, which keeps its own key and takes the newest read's place and time; of two
    copies already listed, the one showing (listed_as; BP app come-back 07). Its About: the newest when the host's own words changed (source_words; Jesse, 2026-11-14:
    "whichever is the newest"), else a longer one fills a thin one, never one the describe step or the cleaning
    wrote (writer_wins); a new cover gets the photo picker's look again (event_photos.py). A re-read never
    puts a waiting Event live, only its check does; an admin's approve or
    decline stands, except a decline for a misread (any review_reason but not_event): when
    the source changes its title, date, time or place, it goes back to pending for another
    look, the same rule as read_events (Jesse, 2026-10-14). A game's title counts only when its teams changed
    or its title was the misread.
  Show-from day (the event-lead-time rule, moved here from the skill): the event date minus
    14 days (everyday), 28 (notable) or 56 (big). With sign-ups closing, it lands at least a
    week before they close: size up if that does it, else the deadline minus 7 days. A re-read
    keeps a day already set unless the date moved.
  Sign-ups (Jesse, 2026-10-17: "if your not able ot signup or go dont recommend it"; BP app watch-every-place 49): an Event
    its own source's item marks closed, or whose sign-ups closed before today, is marked so (club_events.signups_closed_by:
    'listing', 'catalog' for a catalog's program), listed new or long before: the Town feed leaves it out, except for
    someone Going to it or who Hearted it. An item under its own id that says `closed` false, as the catalog's do, opens it
    again; one that says nothing doesn't (the judge writes `closed` only when it is). A page that says it, read by
    signups.py ('page'), is opened only by that page.
  Interest: checked against Interests.all; one not on the list is dropped and named.
  Cancelled (Jesse, 2026-10-15): an event its schedule dropped (THE SCHEDULE LINE) is kept and
    marked cancelled, never deleted; its title stays as written (the app shows a Canceled tag,
    ticket 12), and the Town feed leaves it out unless someone Hearted it. Back on the schedule,
    it is restored.
  Area news (BP app area-news 02; Jesse, 2026-12-22): a news outlet (a registry entry marked `outlet: yes`) reports on
    the whole area, so its item's `town` decides, whatever `area` word the judge wrote (outlet_place). The Town itself or
    a CSB or SJU story (`campus`): News or an Event as from any source. A town on the town file's `area_towns`, or an
    area on its `area_regions`: News only, written with its `town` and status `staging`, which no feed shows; the
    importance helpers rate it that morning and importance.py publishes it at level 4 or 5; a lower one goes on the
    Friends tab's Community tab alone (`community`, BP app friends 34). Its link is known either way, so no morning reads
    it again. Anywhere else, and an outlet's Event in another town: skipped.
  Local politics (BP app friends 34; Jesse, 2026-12-31): an outlet's story the judge marks `politics` (who runs, who wins,
    a ballot question) is `community` at once, the Town's own too: never in the Town feed.
    One story from several outlets is one News: an outlet's News is asked beside every Newsroom's (told), and this
    morning's News from an outlet that asks for a subscription (`paywall: yes`) are planned after the free ones.
  Game stories (BP app area-news 05; Jesse, 2026-12-22): an outlet's story that names a team with a page (`teams`,
    story_teams) is written published with its `team_ids`, at home or in the area, and skips the Area bar: the Town feed
    shows it to those teams' followers, and to everyone at level 4 or 5 or after a Big game. One with no such team goes
    as any outlet story, with `team_ids` empty: under the bar it stays unseen, never on Community (friends 34).
  Area: town, campus, game and announced are kept; outside is skipped, and so is "town" when the item's
    own town or ZIP says otherwise. Outside St. Joseph, the place line carries its town
    ("Saint John's Abbey Arboretum, Collegeville"). Past events and unreadable items are
    skipped one by one, with the reason in the summary.

EXISTING (--existing): the events already in the list, from yesterday on (cancelled ones
  included, with cancelled_at), with their mentions: `db` reads them over the service role key; a file holds the JSON that
  `select public.listed_for_writer()` returns.
"""

import argparse, copy, json, re, secrets, sys
from collections import Counter
from datetime import date, datetime, time, timedelta, timezone
from itertools import groupby
from pathlib import Path
from urllib.parse import parse_qsl, quote, urlencode, urlsplit, urlunsplit

sys.path.insert(0, str(Path(__file__).resolve().parent))
from read_events import BOUND_GENERIC, LOCAL, SCHOOL_KIND, clock, ours
from db import DbError
from run import Supabase
from towns import TOWNS, DEFAULT, lookup
import registry
import two_checks
from where import TOWN_KEYS, Where, longest_inside, online, place_key, town_key
import where as places_at
import writer_wins
from writer_wins import SOCIAL_LINK

LEAD = {"everyday": 14, "notable": 28, "big": 56}
AREAS = {"town", "campus", "game", "announced", "outside", "area"}
# The registry's trust words (ADR-001); "secondhand" is the spec's word for squishy.
TRUST = {"official": "official", "secondhand": "squishy", "squishy": "squishy"}
# The kinds of News the reads show (private.news_cards); news_cases.json holds the two to the same list.
NEWS_CATEGORIES = {"announcement", "road", "school", "campus", "business"}
STOP = set("a an and at by for from in of on the to with".split())
# Words that tell two games at one place apart; both titles must carry the same ones.
# A lower level's title carries it: "· C-squad", "· 9th grade", "· Middle school" (school-activities 03).
TEAM = set("jv varsity junior reserve freshman sophomore boys girls men women mens womens squad grade 9th middle "
           "ms 6th 7th 8th csquad bsquad".split())  # words() reads "C-squad" as "csquad"
# Words that name the town or a kind of spot rather than which place: "Centennial Park
# shelter" and "Millstream Park shelter" are two places, and so are "St. Cloud Apollo High
# School" and "St. Cloud Tech High School".
PLACE_STOP = STOP | set("st saint joseph collegeville mn minnesota united states usa county road rd street "
                        "ave avenue east west north south suite park shelter hall center centre building "
                        "room gym lot parking map theater theatre high middle intermediate elementary school".split())
# Meetings whose listing names no room, and where the host's agendas say they always meet: each
# town file's meets_at, keyed by the town's label (the `home` the writer passes around).
MEETS_AT = {t["label"]: [(m["host"], re.compile(m["titles"]), m["place"]) for m in t.get("meets_at") or []]
            for t in TOWNS.values()}
# Times a source sends wrong, and the right ones (each town file's wrong_times): (the source's own id, the wrong start it
# sends) -> the right start and end. Only that exact start is swapped, so a real move still lands (BP app backlog 39).
WRONG_TIMES = {(str(w["id"]), w["sent"]): {k: datetime.fromisoformat(w[k]).replace(tzinfo=LOCAL).isoformat() if w.get(k) else None
                                           for k in ("start", "end")}
               for t in TOWNS.values() for w in t.get("wrong_times") or []}
HOME = TOWNS[DEFAULT]["label"]
INTERESTS_SWIFT = Path(__file__).resolve().parents[2] / "BlockParty" / "Backend" / "Interests.swift"
MIGRATIONS = Path(__file__).resolve().parents[2] / "supabase" / "migrations"


def whole_repo(path):
    """A file outside sources/: a copy of sources/ alone (git archive ... sources) doesn't have it,
    and the morning's scripts loaded but couldn't run (2026-10-26). Say so instead of crashing."""
    if not path.exists():
        raise FileNotFoundError(f"{path} is missing: run from a whole checkout, not a copy of sources/ alone")
    return path


def writes():
    """The newest migration that makes public.apply_judged: the self-tests read the SQL the database
    runs today, whatever the file is called."""
    return max(p for p in whole_repo(MIGRATIONS).glob("*.sql")
               if re.search(r"create\s+(or\s+replace\s+)?function\s+public\.apply_judged\s*\(", p.read_text(), re.I))


def interest_ids(swift=INTERESTS_SWIFT):
    """The shared interest list lives in the app (Interests.all); read it, never copy it."""
    return re.findall(r'Interest\(id: "([a-z_]+)"', whole_repo(swift).read_text())


def words(text, stop=STOP):
    text = (text or "").lower().replace("'", "").replace("’", "")
    text = re.sub(r"(?<=[a-z])-(?=[a-z])", "", text)  # "Boo-tique" is "Bootique", "pre-orders" "preorders"
    text = re.sub(r"\binfo\b", "information", text)  # the district's Facebook and its schools' calendars (watch-every-place 70)
    text = re.sub(r"\bmiddle level\b", "middle school", text)  # Kennedy's calendar says both of one night (ledger row 985)
    return {w for w in re.findall(r"[a-z0-9]+", text)
            if len(w) > 1 and w not in stop and not re.fullmatch(r"5\d{4}", w)}


def same_title(a, b):
    """One title's words all inside the other's ("Plant Bingo" in "Plant Bingo night"), and
    the same team words: "football" vs "volleyball", "JV" vs none, stay two events."""
    return bool(a and b) and (a <= b or b <= a) and a & TEAM == b & TEAM


def same_place(a, b):
    # ponytail: word overlap, not geocoding. A place named on one page and only its street
    # address on another stays two events; add coordinates if those duplicates pile up.
    return bool(a and b) and len(a & b) / min(len(a), len(b)) > 0.5


def within_hour(a, b):
    if a["at"] is None and b["at"] is None:
        # Two all-day listings a day apart are one: White Peony's site started Bootique Week on
        # Sunday, its Instagram on Monday (2026-10-26).
        return abs(a["day"] - b["day"]) <= timedelta(1)
    if a["at"] is None or b["at"] is None:
        # A post that gives no time is the same day's timed listing of it: Milk & Honey's
        # "Yoga, Sauna & Cider" and its site's 6:30 PM "Sauna, Yoga, Ice Bath, Cider"
        # (Jesse, 2026-10-27: "merge events that have minimal info on specific time").
        return a["day"] == b["day"]
    return abs(a["at"] - b["at"]) <= timedelta(hours=1)


def same_event(a, b):
    if not a["place"] and not b["place"] and a["at"] is not None:
        return a["at"] == b["at"] and same_title(a["title"], b["title"])
    if not (a["place"] and b["place"]):
        # One gives no place: the same registry place (where()) and the very same start, or the
        # same day with one or both giving no time. Or one host's own two listings of one start: no place
        # reads as the poster's own, so the City's "Youth Dodgeball" with none missed its "Youth dodgeball"
        # at Kennedy (2026-11-04).
        same_start = a["at"] == b["at"] or a["at"] is None or b["at"] is None
        one_host = a["at"] is not None and a["at"] == b["at"] and a["poster"] == b["poster"]
        return (bool(a["entry"]) and a["entry"] == b["entry"] or one_host) and a["day"] == b["day"] and same_start \
            and same_title(a["title"], b["title"])
    # One registry place under two names ("City Hall", "75 Callaway St E") is one place (2026-10-27:
    # the City's Planning Commission was listed twice).
    return within_hour(a, b) and (same_place(a["place"], b["place"]) or bool(a["entry"]) and a["entry"] == b["entry"]) \
        and same_title(a["title"], b["title"])


def real_uid(uid):
    """The source's own id. "page:" is made up here from the start and title; "board:" is the
    town board row an event was moved from (ticket 01), not anything its source gave it. "fb:" keys one host's
    Facebook event (watch-every-place 24) and is matched exactly, by host, like "page:"; it is no own id, since a
    co-host lists the same number and must stay a Mention, never write a second row or beat the host's calendar."""
    return bool(uid) and not str(uid).startswith(("page:", "board:", "fb:"))


def posted_twice(a, b):
    """One listing a source posted twice under two ids: the very same title, day, start and place.
    The campus calendar posted the winter's games again on 2026-10-28, and each showed twice in
    the Town feed and lost its live score. Two levels of one game differ in their titles ("C-squad",
    "C2-squad"), and a doubleheader in its start.
    ponytail: two activities at one meet under one title become one, its first activity's; compare
    activity_name once listed_for_writer returns it, if such pairs show up."""
    return a["title"] == b["title"] and a["day"] == b["day"] and a["at"] == b["at"] and same_event(a, b)


def listed_twice(a, b):
    """One host's Event under two of its own ids and two wordings (BP app loopholes 11; Jesse, 2026-11-05): the same
    host, start to the minute and place, one name inside the other with the same team words (same_event). Cathedral's
    calendar listed its Knowledge Bowl meet three times, each with its own id and a longer name, and all three showed
    in the Town feed. Never a game or a followers-only listing: a school's meets look alike and aren't, as Sartell's
    "Mora Invite" (boys, Welia Center) and "Mora Invitational" (girls, main gym)."""
    return a["poster"] == b["poster"] and a["at"] is not None and a["at"] == b["at"] \
        and not (a["game"] or b["game"] or a["followers"] or b["followers"]) and same_event(a, b)


def one_meet(a, b):
    """One host's one meet under its own two or three ids (BP app Town data loop, ledger row 192): Bound listed Apollo's
    Knowledge Bowl meet on Jan 23 as "Knowledge Bowl Meet" at 9 AM, "Apollo Meet" at 8:30 AM and "TBD Knowledge Bowl vs
    North Branch" with no time, and two showed in the Town feed. The same host, activity, day and place, starts at most
    30 minutes apart (one with no time: the same day), not a game. An hour apart stays two, as a
    choir's 6 PM and 7 PM concerts; another activity too, as Sartell's boys' and girls' Mora meets.
    Two followers-only ones are one only when just one has a time and they go by one name (meet_name): Bound listed "Section
    8AA Gymnastics Meet", 6:30 PM, again as "Section 8AA Gymnastics Championship" with none (BP app watch-every-place 89),
    while a school's JV and varsity meets share a day and a gym."""
    if not (a["activity"] and a["activity"] == b["activity"] and a["poster"] == b["poster"] and a["day"] == b["day"]) \
            or a["game"] or b["game"] or not (same_place(a["place"], b["place"]) or bool(a["entry"]) and a["entry"] == b["entry"]):
        return False
    if a["followers"] or b["followers"]:
        return a["followers"] == b["followers"] and (a["at"] is None) != (b["at"] is None) and bool(meet_name(a)) and meet_name(a) == meet_name(b)
    return a["at"] is None or b["at"] is None or abs(a["at"] - b["at"]) <= timedelta(minutes=30)


def meet_name(f):
    """A meet's title without its activity's words in any form ("Swimming and Diving", "Swim and Dive") and its kind's
    ("Meet", "Championship"); its level, its boys or girls and all else stay: "Section 8AA" with "Boys", "JV" or "Finals"."""
    said = tuple(w.removesuffix("ing")[:4] for w in words(f["activity"]) - TEAM)
    return {w for w in f["title"] if w in TEAM or not (w.startswith(said) or NOT_A_TEAM.fullmatch(w))}


def bare_game(a, b):
    """A post's game that names no sport (`b`), told again of a game its school's calendar lists (`a`): the same poster,
    day and start (or no time in the post), "vs" and every word of the post's title in the game's. Apollo's Facebook
    "Apollo vs Champlin Park" went up beside its calendar's "Apollo Boys Basketball vs Champlin Park", both 5:30 PM
    (2026-12-28, BP app watch-every-place 72). Only this way round: the listed game keeps its title, sport and teams.
    Of two listed games it fits, either will do: the post's card says nothing theirs don't."""
    return a["sport"] and not b["sport"] and a["poster"] == b["poster"] and a["day"] == b["day"] \
        and (b["at"] is None or a["at"] == b["at"]) and "vs" in b["title"] and len(b["title"]) > 2 and b["title"] <= a["title"]


GENDERS = {"boys", "girls", "men", "women", "mens", "womens"}
LOWER_LEVEL = TEAM - GENDERS - {"varsity"}  # JV, C-squad, 9th grade, middle school: never the league's varsity meet


def one_school_meet(a, b):
    """One school's meet from the league and from the school's own calendar under two names (BP app town-feed 95):
    Cathedral's Bound calendar listed "Granite City Hockey Showcase" at 10 AM and the league "Granite City Showcase: Boys
    Hockey" at 9 AM, Dec 30 and 31 at the Municipal Athletic Complex, and a Cathedral follower got both. The same school,
    day and place, starts within an hour; one copy the league's meet, the other the school's own followers-only listing
    at no lower level ("· JV" stays its own), of the same sport and not the other's boys or girls."""
    if a.get("league_meet") == b.get("league_meet") or a["poster"] != b["poster"] or a["day"] != b["day"] \
            or not within_hour(a, b):
        return False
    meet, own = (a, b) if a.get("league_meet") else (b, a)
    sport = lambda f: words(f["activity"]) - TEAM  # "Hockey, Boys" and "Boys Hockey" are both hockey
    sex = lambda f: (words(f["activity"]) | f["title"]) & GENDERS
    return own["followers"] and not own["game"] and not own["title"] & LOWER_LEVEL and bool(sport(meet) & sport(own)) \
        and not (sex(meet) and sex(own) and sex(meet) != sex(own)) \
        and (same_place(a["place"], b["place"]) or bool(a["entry"]) and a["entry"] == b["entry"])


def same_show(a, b):
    """One show open for days, whoever lists it and whatever day it is read (BP app loopholes 21): two runs over days
    that overlap, at one place (a registry place both name, or the place line), one name inside the other, neither a
    game. The College of Saint Benedict's page lists "Bréagán Art Exhibition" from the day it is read, so each read had
    a new id, and the copy taken out on Nov 13 came back on Nov 16 beside the campus calendar's "Bréagán" (Nov 3 to
    Dec 18). A one-night reception named for the show is no run, so it stays its own Event.
    ponytail: a registry place is a whole campus, so two shows there with one name inside the other ("Senior
    Exhibition", "Senior Thesis Exhibition") would be one; compare the place line too if that ever happens."""
    return a["last"] > a["day"] and b["last"] > b["day"] and a["day"] <= b["last"] and b["day"] <= a["last"] \
        and not (a["game"] or b["game"]) and same_title(a["title"], b["title"]) \
        and (bool(a["entry"]) and a["entry"] == b["entry"] or same_place(a["place"], b["place"]))


def its_nights(show, groups):
    """A show's nights, when `show`, as it is read, is a run of days with no time (BP app watch-every-place 80): found Events under the
    very same name, by the same host at the same place for the same people, one with a time on every day of the run. The run
    read again is then the first one's Mention: the Prep's theatre page says "March 4-7" all season, and each night has its
    own time on its calendar. With one day short, or anything else apart, they are two things (a "Book Fair" at Kennedy and one at
    Colts Academy; a gallery show and its two evenings)."""
    if show["at"] or show["game"] or show["last"] <= show["day"]:
        return []
    nights = [g for g in groups for f in [g["facts"]] if f["at"] and not f["game"] and show["day"] <= f["day"] < show["last"]
              and f["title"] == show["title"] and f["poster"] == show["poster"] and same_place(f["place"], show["place"])
              and f["followers"] == show["followers"]
              and ((g["old"]["status"] == "approved" or waits(g["old"])) and not g["old"].get("cancelled_at") and g["old"].get("found", True)
                   if g["old"] else g["items"])]
    whole = len({g["facts"]["day"] for g in nights}) == (show["last"] - show["day"]).days  # `last` of a read is the midnight after
    return sorted(nights, key=lambda g: g["facts"]["day"]) if whole else []


def two_hosts(a, b):
    """One Event from two hosts (BP app smooth-mornings 08): "one" when two copies fall on the same day,
    at one place, under the same name at agreeing times; "maybe" when the day, a place both lines
    name and the times match and the names only share a word (Sunny Mary Meadow's "Indoor Farmers
    Market" and "Holiday Market"), for Jesse to settle while both stay; else None. A word in common
    keeps a game and a lecture at one campus that evening from being asked about.
    - One place: the same place line (same_place), a registry place both lines name (spots: "25 First
      Ave NW" is both shops in that building, a venue is its place's), or a line the registry doesn't
      know from a host the other copy names, on its own grounds (the sisters' Monastic Cemetery and the
      campus calendar's Saint Benedict's Monastery). A pair with no place on one merges only by same_event;
      here it is "maybe" at one registry place (where(): no place is the poster's own) under names sharing a
      word (smooth-mornings 13: Sal's "Puzzle Mania" and the City's "Fall Adult Puzzle Competition" at Sal's).
    - The same name: same_title on the words left once filler and the other copy's host's name are
      taken out ("Free Twinkle & Toast at White Peony Friday" from W|R Home is "Twinkle & Toast", inside
      "Twinkle & Toast: Holiday Launch"). Only the other host's name comes out: a host's name in its own
      title can be a team's, so CSB Athletics' "CSB Soccer vs Hamline" and SJU Athletics' "SJU Soccer vs
      Hamline" stay two. On the host's grounds alone, the names must be the very same (the procession):
      most unknown spots are away games, and Apollo's "Girls JV" at Rush City is not Upsala at Apollo.
    - Agreeing times: within an hour, or one all day (within_hour); the Event keeps the time (plan).
    - A title that names the other copy's host is "maybe" wherever each says it is (BP app backlog 61; Jesse,
      2026-12-15): Krewe's "Flour & Flower Pizza Night" at Krewe, from JoeTown's post, and Flour & Flower Bakery's
      own "Pizza night" at the bakery, on Dec 14."""
    if a["day"] != b["day"] or not within_hour(a, b):
        return None
    mine, theirs = ({w for w in f["title"] if w not in host and w.removesuffix("s") not in host}
                    - FILLER - {"annual", "event", "vs"} for f, host in ((a, b["names"]), (b, a["names"])))
    # Two thirds of a name it goes by, its own or its registry `aka`, the town's and a kind of spot's words aside:
    # "Flour & Flower" is Flour & Flower Bakery. Never a game, a meet or a followers-only listing: a school's teams name
    # the other school ("Boys Hockey vs Sartell", "CSB Track and Field vs CSB SJU Invite").
    told = a["poster"] != b["poster"] and not (a["game"] or b["game"] or a["followers"] or b["followers"]
                                               or "vs" in a["title"] | b["title"]) and any(
        (host := words(name, PLACE_STOP)) and 3 * len(host & x["title"]) >= 2 * len(host)
        for x, y in ((a, b), (b, a)) for name in [y["poster"], *aka(y["host"])])
    if not (a["place"] and b["place"]):
        return "maybe" if a["entry"] and a["entry"] == b["entry"] and mine & theirs or told else None
    named = bool(a["spots"] & b["spots"]) or same_place(a["place"], b["place"])
    # ponytail: an unknown spot is taken for its host's own grounds, so a school's away game reads as at the
    # school, and only the very same name merges on it. Use coordinates if that ever merges wrong.
    grounds = not a["spots"] and a["host"] in b["spots"] or not b["spots"] and b["host"] in a["spots"]
    if not (named or grounds):
        return "maybe" if told else None
    if same_title(mine, theirs) and (named or mine == theirs):
        return "one"
    return "maybe" if named and mine & theirs or told else None


def maybe_one(g, f):
    """The same day, and one place, one title inside the other or two_hosts' "maybe": kept apart, both stay, and the
    morning report asks Jesse ("Maybe the same")."""
    return g["facts"]["day"] == f["day"] and (same_place(g["facts"]["place"], f["place"]) or same_title(g["facts"]["title"], f["title"])
                                              or two_hosts(g["facts"], f) == "maybe")


def kept_apart(listed, ids, home=HOME):
    """plan()'s "kept apart" notes for the listed Events `ids` beside the other live ones that day. A social check's own
    notes end in its answer, which no one reads: Krewe's "Flour & Flower Pizza Night", written by the Dec 8 evening
    check, showed beside Flour & Flower Bakery's own "Pizza night" until it was taken out by hand (BP app backlog 61). A game
    and an Event that is none are never asked about: at a school that is every game that evening."""
    live = [group(r, home=home) for r in listed if r.get("status") == "approved" and not r.get("cancelled_at")]
    return [f"kept apart: {g['old']['title']!r} and {o['old']['title']!r} on {g['old']['event_date']}; if they are one event, "
            "Jesse settles it" for g in live if g["id"] in ids for o in live
            if o is not g and (o["id"] not in ids or str(o["id"]) < str(g["id"])) and o["facts"]["game"] == g["facts"]["game"]
            and maybe_one(o, g["facts"])
            and not own_ids_differ(o, g["old"]["source_name"], g["old"]["source_uid"], g["facts"])]


def joins(g, f):
    """A copy joins a group by same_event with its first copy, or by two_hosts with every copy in it: a
    shared address is all its shops, so JoeTown's "Holiday Open House" at 25 First Ave NW must not make
    White Peony's and W|R Home's, each at its own shop, one. Or it is a copy already in it posted twice (own_ids_differ)."""
    return same_event(g["facts"], f) or one_meet(g["facts"], f) or one_school_meet(g["facts"], f) or bare_game(g["facts"], f) or all(same_event(x, f) or two_hosts(x, f) == "one" or renamed(x, f)
                                            for x in [g["facts"], *(ev["facts"] for _, ev in g["items"])]) \
        or any(posted_twice(ev["facts"], f) for _, ev in g["items"])


def renamed(a, b):
    """One host's Event under two names (smooth-mornings 08): Sartell High School's calendar listed "Fall Play"
    and its Instagram "The Crucible", at its Performing Arts Center at 7 PM on Oct 29 and 30 and 2 PM on Oct 31.
    The same poster, start to the minute and place line, one copy a listing with its own id and the other a
    post, neither a game, and names with no word in common: a calendar's plain name and the show's own. Names
    sharing a word are two of a kind, as the City's "City Council Meeting" and "City Council Work Session" at
    6 PM. Two listings with their own ids stay two (own_ids_differ), and so do two posts: one post can be two
    things at once ("Trunk or Treat and chili cook-off at 5")."""
    return (a["names"] == b["names"] and a["own_id"] != b["own_id"] and a["at"] is not None and a["at"] == b["at"]
            and bool(a["place"]) and a["place"] == b["place"] and not (a["game"] or b["game"])
            and not (a["title"] - a["names"]) & (b["title"] - b["names"]))


def facebook_event(url):
    """A Facebook event's own number, from its link. A post's link doesn't count: one post can be two things."""
    found = re.search(r"facebook\.com/events/(\d+)", url or "")
    return found and found[1]


def one_facebook_event(g, row, facts):
    """One host's one Facebook event under a new name: the same event number on the same day, at agreeing times,
    whatever the titles (Jesse, 2026-11-05). The judge words a title anew on each read, and two names that don't fit
    inside each other showed as two Events: Stone Road's "Stone Road Live" and "Stone Road at The La Playette".
    A host under two spellings is one host (Jeanne B's Tours, and Tours & Shoppe). Times must agree because one
    event page can list a matinee and an evening show, and plan asks only when the read gives the number one start:
    the WinterWalk's page is a festival's acts, and Groovy Shoes (6 PM) took the harp ensemble's 5:30 (BP app
    watch-every-place 52). Another host's listing of it stays a question for the review."""
    number = facebook_event(row["source_url"])
    return bool(number) and g["facts"]["day"] == facts["day"] and within_hour(g["facts"], facts) and any(
        facebook_event(m.get("source_url")) == number
        and same_title(words(m.get("source_name")), words(row["source_name"])) for m in g["mentions"])


def spots(place):
    """Every registry place a place line names (where.names_index): the line whole, or else the longest
    name inside it and in each of its parts ("White Peony and WR Home" names both shops)."""
    key = place_key(place)
    if key in names():
        return set(names()[key])
    out = set()
    for part in [place or "", *re.split(r"\s+(?:and|&)\s+", place or "")]:
        k = place_key(part)
        inside = longest_inside(k, names())
        out.update(names().get(k) or (names()[inside] if inside else ()))
    return out


def own_host(f):
    """Posted by the place's own host: one its line names, or a line naming no registry place (its grounds)."""
    return f["host"] is not None and f["host"] in (f["spots"] or {f["host"]})


def back_home(was, old, ev):
    """A page's re-read that changes one thing, the place, from a registry place that isn't its poster's to its poster's
    own (or to none): the judge missed the place the listing names. The Church of Saint Joseph's calendar lists "Advent
    Reconciliation Service/St. John the Baptist"; it was read there on Nov 17 and at the calendar's own church on Nov 21
    and 23, the rule in title-and-place notwithstanding (BP app watch-every-place 45). Of the 109 Events moved by Nov 23,
    no real move looked like this. A source with ids of its own speaks for itself."""
    now, row = ev["facts"], ev["row"]
    return (bool(was["entry"] and now["host"]) and was["entry"] != now["host"] and row["place_entry_id"] == now["host"]
            and now["entry"] == now["host"] and not real_uid(old.get("source_uid"))
            and (was["day"], was["at"]) == (now["day"], now["at"]) and same_title(was["title"], now["title"]))


def unsaid_move(old, was_entry, ev, said):
    """A re-read that moves a listed Event to a place its source's own words never name (BP app backlog 52): The Magic of
    Motown went to the Great Hall on Dec 12, which shares Saint John's address with Humphrey, while Moxie Events' own words
    said "Stephen B. Humphrey". A move lands when its new place's words, or any name the registry gives its new Place, are
    in those words, or its source is that Place's own host. A source whose words weren't read (a calendar, Bound, a feed)
    speaks for itself: its place line is its words. A new line inside the old one, or the old inside it, is no move."""
    row, now = ev["row"], ev["facts"]
    was, new = words(old.get("location")), words((row["location"] or "").split(",")[0])
    if not said or not new or not was or new <= was or was <= new or now["host"] and row["place_entry_id"] == now["host"]:
        return False
    said = words(said)
    named = new <= said or row["place_entry_id"] != was_entry and any(
        row["place_entry_id"] in ids and not k[:1].isdigit() and words(k) and words(k) <= said for k, ids in names().items())
    return not named


def place_facts(place, poster):
    """What two_hosts reads of where an event is and who posted it."""
    return {"spots": spots(place), "host": places().get(place_key(poster)), "names": words(poster)}


def listed_as(by_uid, games, source, uid):
    """The listed Event a read is: by its source and id, and a Bound id by the id alone, since Bound lists one game under
    one id on every school in it (BP app come-back 07: the second school's copy, under another title or at a moved gym,
    made a second row). Of two copies listed, the one showing (a copy taken out or called off stays so), then the read's
    own school's."""
    own = by_uid.get((source, uid))
    hidden = lambda g: g["old"]["status"] != "approved" or bool(g["old"].get("cancelled_at"))
    return min(games.get(uid, ()), key=lambda g: (hidden(g), g["old"]["source_name"] != source, g is not own), default=own)


SITTING = re.compile(r"\d{4}-\d\d-\d\d/?$")  # a link's own day: ".../event/taize-prayer/2027-01-15/"


def same_sitting(groups, source, uid, url):
    """The listed Event a source's dated link already is, when either id is a run's. The diocese's paper gives a sitting
    its own id while its page has others in the feed, and the page's `run:` id while it is the only one, so the same
    listing changes ids from morning to morning, and a run is matched by its id alone. Once its host takes the Event over
    (host_listing) the row no longer holds the other id, and the paper's copy would come back as a second card."""
    page = SITTING.sub("", url or "")
    if not page or page == url:
        return None
    return next((g for g in groups for m in g["mentions"] if (m["source_name"], m.get("source_url")) == (source, url)
                 and f"run:{page}" in (uid, m.get("source_uid"))), None)


def waits(row):
    """A found Event waiting for its check (event_check.py): not shown yet, and nobody's decline."""
    return row.get("status") == "pending" and row.get("review_reason") is None


def host_listing(g):
    """The read that takes a listed Event over: its host's own calendar's, when the Event was listed first from someone
    else's list (Jesse, 2026-12-30). The School of Theology's talk of 2027-01-15 came from the diocese's paper ten days
    before the School's calendar; the paper has no page in the app, so the Event page showed no host. Only a calendar's
    own id, and only at a place the host's own line names: the City's calendar listing a church's supper takes nothing. One the
    check already put under that host (event_check) is taken over too; one under any other name was set by hand, and stays."""
    old, by = g["old"], lister(g["old"])
    trust = lambda source: {m.get("trust") for m in g["mentions"] if m["source_name"] == source and m.get("sure") is not False}
    if not (old["status"] == "approved" or waits(old)) or not old.get("found", True) or old.get("cancelled_at") \
            or trust(by) != {"squishy"}:
        return None
    return next((ev["row"] for _, ev in g["items"] if ev["row"]["source_name"] != by and old["source_name"] in (by, ev["row"]["source_name"])
                 and "official" in trust(ev["row"]["source_name"]) and real_uid(ev["row"]["source_uid"])
                 and not ev["show"] and not ev["facts"]["game"] and ev["facts"]["host"] in ev["facts"]["spots"]
                 and same_event(g["facts"], ev["facts"])), None)


def lister(row):
    """Whose calendar a listed Event is read from: the one its id is from. Its host (source_name) may be another:
    Apollo's calendar lists Kennedy's musical (BP app right-host). Every rule that joins listings goes by the lister. A listing's
    id can move (a school calendar's holds its hours), its link doesn't: 61 of 1,817 rows had no Mention with their id."""
    host = row.get("source_name") or ""
    for key in ("source_uid", "source_url"):
        names = [m["source_name"] for m in row.get("mentions") or () if m.get(key) and m[key] == row.get(key)]
        if names:
            return host if host in names else names[0]
    return host


def entry_at(entry_id):
    """The registry's entry with this id, or {}."""
    return next((e for e in entries() if e["id"] == entry_id), {}) if entry_id else {}


def is_school(entry_id):
    return entry_at(entry_id).get("category") in ("school", "nearby-school")


# "Kennedy Theater presents: High School Musical Jr.": a title that says who puts it on, before tidy_title drops it.
PRESENTS = re.compile(r"^(.{3,60}?)\s+presents?\b:?\s+(?=\S)", re.I)


def is_theater(source):
    """A theater sells its season, so it is the host of what it lists, whoever performs or presents (Jesse, 2026-12-31)."""
    return "theat" in (entry_at(places().get(place_key(source))).get("category") or "")


def says_host(it):
    """The host an item's own title names, by its name in the registry, or None. Never on a theater's own calendar."""
    m = PRESENTS.match(it["title"].strip())
    named = m and places().get(place_key(m[1]))
    own = places().get(place_key(it["source_name"]))
    if not named or is_theater(it["source_name"]):
        return None
    return it["source_name"].strip() if named == own else entry_at(named)["_name"]


def who_hosts(g, primary):
    """(who puts an Event on, the schools it is made with: their entry ids), from every listing of it read this morning.
    A listed Event whose host is not its lister, or was changed since (judge_was), was settled before (here, by event_check's
    helpers, by hand): it stays. So does a theater's.
    High School Musical Jr. was under Apollo for a month, whose calendar listed Kennedy's show first (BP app right-host;
    Jesse, 2027-01-01). The first that holds:
    1. a listing's own words name the host (says_host);
    2. the calendar it is listed on marks it as another body's: District 742's, on Kennedy's page (read_events `calendars`);
    3. it is under one school and another school's own calendar has it too: the school a title names, else both, the one
       whose building it is in first. A co-host is a Place, so never a school with only a team page. An Event a third
       body puts on stays its own (District 742's parent nights);
    4. whoever lists it. A game or a meet is always that."""
    evs = [primary[1], *(ev for _, ev in g["items"] if ev is not primary[1])]
    old = g["old"]
    now, listed_by = (old["source_name"], lister(old)) if old else (primary[1]["row"]["source_name"],) * 2
    if any(ev["facts"]["game"] or ev["facts"]["league_meet"] or ev["row"]["meet_teams"] for ev in evs) \
            or is_theater(listed_by) \
            or old and (is_game(old) or old.get("meet_teams") or now != listed_by or "source_name" in (old.get("judge_was") or {})):
        return now, []
    lists = {ev["facts"]["host"] for ev in evs if is_school(ev["facts"]["host"])}
    marked = (ev["marked"] for ev in evs if ev["marked"] and (ev["row"]["source_name"] == listed_by or not old and len(lists) > 1))
    if said := next((ev["says"] for ev in evs if ev["says"]), None) or next(marked, None):
        return said, []
    base, at = places().get(place_key(now)), primary[1]["row"]["place_entry_id"]
    if not is_school(base) or not old and any(ev["marked"] or not is_school(ev["facts"]["host"]) for ev in evs) \
            or any(NOT_A_TEAM.search(ev["row"]["title"]) for ev in evs):
        return now, []
    schools = [base, *sorted({ev["facts"]["host"] for ev in evs if ev["own"]} - {base})]
    if at in lists and at not in schools:
        schools.append(at)
    if len(schools) < 2:
        return now, []
    # "High School Musical Performance at Apollo" names where it is, not who puts it on.
    title = " ".join(re.split(r"\s(?:at|@)\s", ev["row"]["title"], flags=re.I)[0] for ev in evs)
    named = [e for e in schools if re.search(rf"\b{re.escape(entry_at(e)['_name'].split()[0])}\b", title)]
    can = lambda e: entry_at(e).get("category") == "school"
    first = named[0] if len(named) == 1 else at if at in schools and (at == base or can(base)) else base
    return now if first == base else entry_at(first)["_name"], [] if named else [e for e in schools if e != first and can(e)][:2]


def own_ids_differ(g, source, uid, facts):
    """The source itself gave the two their own ids: two events, however alike, unless posted or listed twice. Posted
    twice beside this morning's copy counts too: a listed row whose title was fixed by hand ("SJU Swim and Dive vs
    Gustavus") still gets the campus portal's copy by its id, and SIDEARM's copy of the very same listing joins it
    (BP app sourcing-costs 04)."""
    seen = ([dict(g["old"], source_name=lister(g["old"]))] if g["old"] else []) + g["mentions"]
    return real_uid(uid) and any(m["source_name"] == source and real_uid(m.get("source_uid"))
                                 and m["source_uid"] != uid for m in seen) \
        and not posted_twice(g["facts"], facts) and not listed_twice(g["facts"], facts) and not one_meet(g["facts"], facts) \
        and not one_school_meet(g["facts"], facts) and not any(posted_twice(ev["facts"], facts) for _, ev in g["items"])


# Title and place wording (.claude/skills/title-and-place). Every posting passes through here,
# from the readers and the judge alike, so a card reads the same whoever found it.
COLLEGES = ((re.compile(r"\bCollege of (?:Saint|St\.?) Benedict(?:'s)?\b"), "CSB"),
            (re.compile(r"\b(?:Saint|St\.?) John'?s University\b"), "SJU"))
# Both colleges at once are "CSB SJU": no slash, no "and" (Jesse, 2026-10-14).
BOTH = re.compile(r"\bCSB\s*(?:/|\+|&|\band\b)\s*SJU\b", re.I)
STREET = re.compile(r"^\d|\b(avenue|ave|street|st|road|rd|drive|dr|lane|ln|plaza|boulevard|blvd|way|highway|hwy|"
                    r"court|ct|parkway|pkwy)\.?(\s+(north|south|east|west|[nsew]|[ns][ew]|(north|south)(east|west)))?$", re.I)
WEEKDAYS = r"(mon|tues|wednes|thurs|fri|satur|sun)days?"
TITLE_MAX = writer_wins.FIELDS["title"]["max"]
# A weekday in a title that isn't the Event's own day, with any time of day after it; a day's own name ("Black
# Friday", "Shop Small Saturday") isn't one.
OTHER_DAY = re.compile(r"(?<!Black )(?<!Pink )(?<!Cyber )(?<!Small )(?<!Good )(?<!Ash )(?<!Palm )(?<!Easter )"
                       r"\b(Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day\b(?:\s+(?:Morning|Afternoon|Evening|Night))?", re.I)
# A News title gets its card's 2 lines (BP app inside-cards 13; Jesse, 2026-11-07: measured, on his 402 pt phone):
# BP Event Heading at 19 pt in 234 pt, once News has its heart (402 - 32 column - 16 - 56 logo - 14 - 16 - 34 heart).
# Each character's width at 19 pt was read once from the font (BP app docs/plans/inside-cards/assets/13-news-titles);
# wrapped at spaces, they agree with the phone's wrap on 345 of 346 News titles and never call a long one short.
# ponytail: a new heading font or card width means reading these again with that folder's wrap.py.
HEADLINE_ROOM, HEADLINE_LINES = 234, 2
HEADLINE_WIDTHS = dict(zip(
    " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~é—’“”",
    (4.09, 5.07, 10.22, 16.43, 10.57, 16.89, 14.95, 4.88, 6.73, 6.56, 7.39, 11.34, 5.07, 7.87, 4.9, 10.34, 14.63, 7.03,
     13.53, 13.7, 14.63, 13.85, 14, 12.29, 14.16, 14, 5.24, 5.24, 11.1, 11.1, 11.1, 13.15, 16.93, 17.37, 14.31, 16.07,
     14.95, 13.01, 12.54, 16.23, 14.46, 4.83, 13.98, 15.11, 12.22, 18.32, 14.8, 16.97, 14.31, 16.97, 14.63, 14.46, 14.31,
     14.31, 17.14, 23.66, 16.8, 16.8, 14.63, 5.28, 5.28, 5.28, 8.92, 10.57, 6.33, 13.24, 14.38, 13.89, 14.38, 13.74, 9.96,
     14.55, 13.24, 4.71, 6.69, 13.57, 4.88, 21.43, 13.41, 14.42, 14.74, 14.59, 11.76, 13.09, 10.09, 13.76, 15.41, 21.57,
     15.09, 15.26, 13.41, 6.35, 4.94, 6.35, 11.1, 10.57, 19, 4.88, 10.22, 10.22)))
# An Event's limits are writer_wins.FIELDS's (codebase-health-3 12).
NEWS_TITLE_MAX = writer_wins.FIELDS["news title"]["max"]  # every News title since July at 30 or fewer fits
PRICE_MAX = writer_wins.FIELDS["price"]["max"]  # a price shows whole on the Event page, on as many lines as it needs
ABOUT_MAX = writer_wins.FIELDS["description"]["max"]
OUR_ABOUT_MAX = writer_wins.FIELDS["our about"]["max"]  # one our helpers write (BP app short-abouts)


def caps(text):
    """ALL CAPS reads as shouting: a text written all in capitals gets ordinary capitals."""
    if text.upper() != text or not re.search(r"[A-Z]{4}", text):
        return text
    return " ".join(w.capitalize() if len(w) >= 4 else w for w in text.split(" "))


# A "." after these is not a sentence's end: "St. Joseph", "Fr. Ruff", "7 p.m. at the Hall" (watch-every-place 61).
NOT_AN_END = {"st", "fr", "dr", "mr", "mrs", "ms", "sr", "jr", "rev", "mt", "ave", "no", "vs", "etc", "inc", "co", "hwy",
              "rd", "jan", "feb", "mar", "apr", "aug", "sept", "sep", "oct", "nov", "dec"}
SENTENCE_END = re.compile(r"[.!?]+[\"”’)]*(?=\s)")


def clip(text, n):
    """At most n characters. One that runs over ends at its last whole sentence (an Event page's About never
    stops mid-sentence, watch-every-place 61); with no sentence end in its second half, at a word with "…"."""
    text = (text or "").strip()
    if len(text) <= n:
        return text
    head = text[:n + 1]  # the character after n tells whether a "." at n ends a sentence
    for m in reversed(list(SENTENCE_END.finditer(head))):
        if m.end() < n // 2:
            break
        word = head[:m.start()].rsplit(None, 1)[-1].lower() if head[:m.start()].strip() else ""
        word = word.lstrip("(\"“‘")
        if word in NOT_AN_END or len(word) == 1 or "." in word:  # "St", "J" of "J. Smith", "p.m"
            continue
        return head[:m.end()]
    return text[:n - 1].rsplit(None, 1)[0] + "…"


def gender_of(text):
    """Who an Event is for by gender (BP app town-feed 52): "female" or "male", onboarding's answers, from the judge's
    "women" or "men". None for anything else, so a guess never lifts an Event."""
    t = (text or "").strip().lower()
    return {"women": "female", "woman": "female", "female": "female",
            "men": "male", "man": "male", "male": "male"}.get(t)


def ages_of(text):
    """Who an Event is for by age, as the app shows it (BP app inside-cards 30, like a LEGO box's "18+"): "21+",
    "Ages 6–14" or "Ages 12 and under", from the judge's or a helper's words. None for "all ages", a guess or words
    it can't read, so a wrong age never shows (club_events.ages takes only these three shapes)."""
    t = (text or "").lower().replace("–", "-").replace("—", "-")
    # Grades, a price for some ("kids 12 and under free", "$8 seniors 65+") or a count is no age.
    if re.search(r"grade|\$|free|senior|discount|\boff\b", t):
        return None
    if m := re.search(r"(?<!\d)(\d{1,2})\s*(?:-|to)\s*(\d{1,2})(?!\d)", t):
        lo, hi = int(m[1]), int(m[2])
        return f"Ages {lo}–{hi}" if lo < hi < 99 else None
    if m := re.search(r"(?<!\d)(\d{1,2})\s*(?:\+|(?:and|&|or)\s*(?:up|over|older))", t):
        return f"{int(m[1])}+"
    if m := re.search(r"(?<!\d)(\d{1,2})\s*(?:and|&|or)\s*(?:under|younger)", t):
        return f"Ages {int(m[1])} and under"
    return None


def own_day(title, day):
    """The Event's own day in a title that names another: Church Center calls the parish's Saturday 5 PM and Sunday
    10 AM Mass both "Mass SJ", and the judge wrote "Saturday Evening Mass" for the Sunday ones too (2026-11-19)."""
    m = OTHER_DAY.search(title)
    if not m or m[1].lower() + "day" == day.strftime("%A").lower():
        return title
    return title[:m.start()] + day.strftime("%A") + title[m.end():]


def tidy_title(title, host="", event=True):
    """The card's title, short and plain (the skill's rules); tidying it twice changes nothing.
    A News title keeps its subtitle: there it is often the news itself. So does a game, its night's name
    ("vs Hamline: Senior Night"): `event` is False for both."""
    t = title.strip()
    if len(t) > 2 and t[0] in '"“' and t[-1] in '"”' and not re.search(r'["“”]', t[1:-1]):
        t = t[1:-1]
    t = caps(t)
    for college, short in COLLEGES:
        t = college.sub(short, t)
    t = BOTH.sub("CSB SJU", t)
    # "CSB #15 Hockey": the poll's ranking, not the sport. The campus calendar wrote it from Dec 2, and its re-post of
    # a game already listed as "CSB Hockey" came in as a second Event (watch-every-place 64).
    t = re.sub(r"^(CSB|SJU) #\d+\s+", r"\1 ", t)
    if "CSB" in host and "SJU" in host:
        t = re.sub(r"^CSB SJU\s+", "", t)  # the host line already names both colleges
    # The colleges' own meet: the Athletics calendar writes the hosts as the opponent, "College of
    # Saint Benedict Track and Field vs CSB/SJU" (2026-10-25), which read "CSB Track and Field vs CSB SJU".
    t = re.sub(r"^(CSB|SJU) (.+?) vs\.? CSB SJU$", r"\1 \2 Meet", t)
    t = re.sub(r"\bbenefiting\b", "for", t, flags=re.I)
    t = re.sub(r"\s*\((?:\$|as needed\b|virtual\b|online\b)[^)]*\)", "", t, flags=re.I)  # price, a note
    t = re.sub(r"\s*\([A-Z]{2,6}\)", "", t)                                       # "(FOC)"
    t = re.sub(rf"\s*\([^)]*\b(?:through|until|{WEEKDAYS})\b[^)]*\)", "", t, flags=re.I)  # the schedule
    t = re.sub(r"\s+\(([^()]+)\)$", r" - \1", t)                                     # "(Homecoming)"
    t = re.sub(r"\s*[•·\-–—]\s*(?:virtual|online)$", "", t, flags=re.I)
    t = re.sub(r"^(?:19|20)\d\d\s+|\s+(?:19|20)\d\d$", "", t)                       # the card shows the date
    head, *rest = re.split(r"(?<!\d)\s+[-–—]\s+(?!\d)", t)                            # one colon, then commas
    t = head + (": " + ", ".join(rest) if rest else "")
    t = re.sub(r"\s*@\s*(?:The\b)?", lambda m: " at the" if "The" in m[0] else " at ", t)
    t = re.sub(r"\s*(?<!\b[wW])[/+]\s*", " ", t)                                     # no slash in a title but "w/"
    t = re.sub(r"\s+:", ":", re.sub(r"\s{2,}", " ", t)).strip(" :,-–")
    if event:  # "Kennedy Theater presents: High School Musical Jr." was cut to its first half (watch-every-place 70)
        t = re.sub(r"^.*\bpresents?: (?=\S)", "", t, flags=re.I)
    if event and len(t) > TITLE_MAX and ": " in t and len(t.split(": ", 1)[0]) >= 12:
        t = t.split(": ", 1)[0]  # the name, not its subtitle
    return t or title.strip()


# The game card (game-card 01): a game's sport, two teams and special night, for its card. CSB's
# and SJU's Athletics calendars write games the title-and-place way, "SJU Football vs Concordia:
# Homecoming"; the host's team is the college whose calendar it is. The colleges' own Facebook pages (the registry's
# "SJU Athletic Activities", "CSB Athletic Activities") post games the same way, so a re-read of a post keeps its game
# (BP app data-audit 05, GM-04); only the calendars make a team (CAMPUS_CALENDARS).
CAMPUS_CALENDARS = {"SJU Athletics": ("SJU", "Saint John's"), "CSB Athletics": ("CSB", "Saint Benedict")}
CAMPUS_TEAMS = {**CAMPUS_CALENDARS, "SJU Athletic Activities": CAMPUS_CALENDARS["SJU Athletics"],
                "CSB Athletic Activities": CAMPUS_CALENDARS["CSB Athletics"]}
CAMPUS_GAME = re.compile(r"^(?P<host>CSB|SJU) (?P<sport>.+?) vs\.? (?P<them>.+?)(?:: (?P<night>.+))?$")
# An opponent that names an event, not a team: a meet, a finale, a championship.
NOT_A_TEAM = re.compile(r"\b(meet|finale|invitational|invite|championships?|tournament|classic|relays|open)\b", re.I)
# What can't be a new team's name: what a schedule writes before it knows the team, and what no school's name has.
NOT_A_NAME = re.compile(r"\b(tbd|tba|winner|loser|seed|section|pool|bracket|consolation|semi-?finals?|quarter-?finals?|"
                        r"finals?|playoffs?|opponent|bye|alumni|varsity|jv)\b|[\d#,&()/:@]", re.I)
DIRECTIONS = {"north", "south", "east", "west", "central"}  # "West Junior High": alone, a direction names no school
SHORT_MAX = 20  # characters: what the white card's 112 pt column holds at 13 pt, shrunk to 80%


def team_id(name):
    """A team's row in public.teams: its name as the schedules write it, as a slug."""
    return re.sub(r"[^a-z0-9]+", "-", name.lower().replace("'", "")).strip("-")


def team_name(name):
    """A team's name with no ranking ("#21 ") and nothing in brackets at its end, even a bracket a feed
    cut off ("Kennedy Community MS (Mid")."""
    return re.sub(r"(?:\s*\([^)]*\)?)+\s*$", "", re.sub(r"^#\d+\s+", "", name.strip()))


def team_key(name):
    """A team name as a lookup key."""
    return team_id(team_name(name))


class Known(dict):
    """known_teams(): a name -> team id, and `local`, the ids of the teams with a page in the app (`teams.local`)."""
    local = frozenset()


def known_teams(db=None):
    """Every name a team goes by -> its id (public.teams: id, name, short name, aliases, school name). A team's own id and
    name come first: a co-op's short name ("Brainerd") never takes the name of a team that has it."""
    rows = (db or Supabase()).rest("GET", "teams?select=id,name,short_name,aliases,school_name,local") or []
    known = Known({team_key(n): r["id"] for r in rows for n in (r["id"], r["name"]) if n})
    known.local = frozenset(r["id"] for r in rows if r.get("local"))
    for r in rows:
        # A co-op's short name is often its first school's ("Centennial"), which isn't the co-op.
        short = [] if "-" in r["name"] else [r.get("short_name")]
        # The school's own name ("Sartell High School"), its page's name: a school-only Event's host (backlog 81).
        for n in (*short, *(r.get("aliases") or []), r.get("school_name")):
            if n:
                known.setdefault(team_key(n), r["id"])
    return known


def could_be_a_team(name):
    """Whether a name no team goes by can be a new team (not a placeholder or a kind of event)."""
    return 3 <= len(name) <= 60 and name[0].isupper() and name.lower() not in BOUND_GENERIC \
        and not NOT_A_TEAM.search(name) and not NOT_A_NAME.search(name)


def team_short(name):
    """A new team's short name: whole if it fits, else a co-op's first school, else cut at a word."""
    if len(name) <= SHORT_MAX:
        return name
    name = re.sub(r"^Minneapolis ", "Mpls ", name)
    if len(name) <= SHORT_MAX:
        return name
    first = name.split("-")[0].strip()
    return first if len(first) <= SHORT_MAX else name[:SHORT_MAX + 1].rsplit(" ", 1)[0]


def team_of(name, teams, may_make, made):
    """The team a schedule's name means, as (id, name, is it new), or None. A new team goes by its name with its
    school's kind off ("Breck School" is Breck), so the next spelling finds it. `made` holds this run's new teams,
    so every game's row carries one name for each, and public.apply_judged makes the team with the first row kept
    (Jesse, 2026-11-05: "create the teams profile and card whenever theres a new one that comes up", replacing
    2026-10-26's no reader makes a team)."""
    clean = team_name(name)
    bare = SCHOOL_KIND.sub("", clean)
    for known in (clean, bare):
        if team_id(known) in teams:
            i = teams[team_id(known)]
            return i, made.get(i, known), False
    if not may_make or not could_be_a_team(clean):
        return None
    new = clean if bare.lower() in DIRECTIONS else bare
    i = team_id(new)
    teams[i] = teams[team_id(clean)] = i
    made[i] = new
    return i, new, True


def story_teams(it, teams):
    """The teams with a page in the app (Known.local) that an outlet's game story names in `teams` (BP app area-news 05),
    as ids, in the judge's order; [] for any other story."""
    names = it.get("teams") if isinstance(it.get("teams"), list) else []
    found = (team_of(t, teams, False, {}) for t in names if isinstance(t, str) and t.strip()) if teams is not None else ()
    return list(dict.fromkeys(f[0] for f in found if f and f[0] in getattr(teams, "local", ())))


def game_of(it, title):
    """{"sport", "teams", "occasion"} for a game between two teams, else None."""
    if "game" in it:
        # From a reader, or the judge: whole or nothing, so one bad line never costs the morning.
        g = it["game"] if isinstance(it["game"], dict) else {}
        teams = g.get("teams")
        ok = isinstance(g.get("sport"), str) and g["sport"].strip() and isinstance(teams, list) and len(teams) == 2 \
            and all(isinstance(t, str) and t.strip() for t in teams)
        occasion = g.get("occasion") if isinstance(g.get("occasion"), str) else None
        return {"sport": g["sport"].strip(), "teams": [t.strip() for t in teams], "occasion": occasion} if ok else None
    host = CAMPUS_TEAMS.get(it["source_name"].strip())
    m = CAMPUS_GAME.match(title)
    if not host or not m or m["host"] != host[0] or NOT_A_TEAM.search(m["them"]):
        return None
    them = re.sub(r"^#\d+\s+", "", m["them"])  # "#21 Carleton": a ranking, not the team's name
    return {"sport": m["sport"], "teams": [host[1], them], "occasion": m["night"]}


# A title in the readers' game form: "Sartell Girls Soccer vs St. Cloud", "Boys Basketball vs Willmar · C-squad",
# "CSB Soccer vs Hamline: Senior Night".
GAME_TITLE = re.compile(r"^\S.*? vs\.? (?P<them>.+?)(?: · .+?)?(?:: .+)?$")


# A bar's showing of a game is no game: "Vikings vs Colts on the Big Screen at Bad Habit", "Watch Party: Vikings vs Bears".
SHOWN_AT = re.compile(r"\b(?:game day|(?:watch|viewing) party)\b| vs\.? .+ at ", re.I)


def town_sees(r):
    """Not an Event of a Group the Town can't see: private, or not live (BP app start-a-group 09). Its members alone do.
    The Event of the day and the audience helpers read only these (backlog 20)."""
    club = r.get("clubs") or {}
    return not r.get("club_id") or club.get("status") == "approved" and not club.get("private")


def is_game(e):
    """What a game is (BP app smooth-mornings 06), read the same from a judged item or a listed row,
    for the describe layout: two teams playing a sport. A `game` that names a sport and two teams says so, and so does the
    sport the writer gave a row; else Watch sports and a title in the readers' form, a team after
    its "vs" (or one still to come), not a meet. A game's About is its reader's (read_events.game_about),
    so there is nothing to research. Not the game card's rule (place_photos.game_card), on purpose: a game whose
    other team isn't in `teams` is a game here and a plain card there (codebase-health-2 07)."""
    if not isinstance(e, dict):
        return False
    if e.get("sport") or isinstance(e.get("game"), dict) and game_of(e, ""):
        return True
    m = GAME_TITLE.match(str(e.get("title") or ""))
    return bool(m) and e.get("interest", e.get("category")) == "watch_sports" \
        and not NOT_A_TEAM.search(m["them"]) and not SHOWN_AT.search(e["title"])


def headline_fits(title):
    """Whether a News title fits its card's 2 lines, wrapped at spaces as the phone wraps it. A character the
    font table lacks counts as an M, and a word wider than a line never fits."""
    lines, line, space = 1, 0.0, HEADLINE_WIDTHS[" "]
    for word in title.split():
        w = sum(HEADLINE_WIDTHS.get(c, HEADLINE_WIDTHS["M"]) for c in word)
        if w > HEADLINE_ROOM:
            return False
        if line and line + space + w > HEADLINE_ROOM:
            lines, line = lines + 1, w
        else:
            line += (space if line else 0) + w
    return lines <= HEADLINE_LINES


def long_headlines(items, listed=()):
    """News titles past their card's 2 lines once tidied (headline_fits), for the morning job's model to shorten
    to NEWS_TITLE_MAX in the source's own words (BP app inside-cards 13). `listed`: the News already in the app
    (news_titles_in_db). One there under its long title keeps it, so its re-read lands on its own row (apply_judged
    knows a News by title, source and day) and not on a new one: on 2026-11-08 eight of Kennedy's posts from
    Oct 14 to 29, read again every morning, went up again under short titles (BP app smooth-mornings 14)."""
    have = {(r.get("source_name"), (r.get("title") or "").lower()) for r in listed}
    out = []
    for it in items:
        if isinstance(it, dict) and it.get("kind") == "news" and isinstance(it.get("title"), str):
            source = str(it.get("source_name") or "").strip()
            t = tidy_title(it["title"], source, event=False)
            if not headline_fits(t) and t not in out and (source, t.lower()) not in have:
                out.append(t)
    return out


def long_titles(items, existing=()):
    """Event titles still over TITLE_MAX once tidied, for the morning job's model to shorten by
    the title-and-place skill, never cut mid-word (Jesse, 2026-10-21: three lines don't fit the
    Town's Event of the day poster). Never a game's: it names both teams, however long (Jesse, 2026-12-24, BP app
    event-of-the-day 03); the model once made one "Pequot Lakes Basketball vs Mpls North". An event already
    listed with a short title keeps it (plan), so it isn't asked again."""
    short = {(r.get("source_name"), r.get("source_uid")) for r in existing
             if r.get("source_uid") and len(r.get("title") or "") <= TITLE_MAX}
    out = []
    for it in items:
        if not isinstance(it, dict) or it.get("kind") != "event" or not isinstance(it.get("title"), str) or is_game(it):
            continue
        source = str(it.get("source_name") or "").strip()
        t = tidy_title(it["title"], source)
        if len(t) > TITLE_MAX and t not in out \
                and (source, str(it.get("source_uid") or "").strip()) not in short:
            out.append(t)
    return out


def tidy_place(place, home=HOME):
    """The place line's venue: a named place before its street, no state or ZIP, and no town
    inside the home town (place_line adds any other town)."""
    p = ", ".join(caps(s.strip()) for s in (place or "").split(","))
    for college, short in COLLEGES:
        p = college.sub(short, p)
    p = re.sub(r"\s+at the (CSB|SJU)\b", "", p)
    p = re.sub(r"\s+-\s+", ", ", p)
    games = re.fullmatch(r"([A-Z][\w.' ]*?),\s*Minn\.?(?:\s*[,/]\s*(.+))?", p)  # "St. Joseph, Minn., CSB Stadium"
    if games:
        p = f"{games[2]}, {games[1]}" if games[2] else games[1]
    p = re.sub(r"[\s,]+(?:USA|United States)$", "", p)
    p = re.sub(r"[\s,]+(?:MN|Minn\.?|Minnesota)(?:\s+\d{5}(?:-\d{4})?)?$", "", p)
    p = re.sub(r"[\s,]+\d{5}(?:-\d{4})?$", "", p)
    parts = [s.strip() for s in p.split(",") if s.strip()]
    if parts and not parts[0][0].isdigit():
        parts = parts[:1] + [s for s in parts[1:] if not STREET.search(s)]
    name = re.sub(r"\s+MN$", "", home)
    rest = re.sub(r"^(?:St\.?|Saint)\s+", "", name)
    lead = r"(?:St\.?|Saint)\s+" if rest != name else ""
    trailing = re.compile(r"[\s,]+(?:in\s+)?" + lead + re.escape(rest) + "$", re.I)  # "The House in Saint Joseph"
    p = ", ".join(parts)
    left = trailing.sub("", p)
    return p if re.search(r"\b(?:of|in|at)$", left, re.I) else left or p  # "Church of Saint Joseph" keeps its name


def without_town_start(place, town):
    """A social flag starts its place with the town the post shows, so the judge sees it (social.md): "#duluthmn: The
    Harbor Lofts", "Sartell: Oak Ridge". The judge copies it, and it stays off the card. A reader's "School: Main Gym" stays."""
    start, colon, rest = (place or "").partition(":")
    return rest.strip() if colon and (start.startswith("#") or town_key(start) == town_key(town)) else place


def meets_at(place, host, title, home=HOME):
    """A meeting its host lists with no room is where it always meets (MEETS_AT)."""
    if words(place, PLACE_STOP):
        return place
    return next((p for h, what, p in MEETS_AT.get(home, []) if host.strip() == h and what.search(title)), place)


def place_line(place, town, home):
    """where.place_line, for a line that names a place (more than the town, a street word or a room)."""
    return places_at.place_line(place if words(place, PLACE_STOP) else "", town, home)


def parse_clock(text):
    # ponytail: reads "7 PM", "6:30 pm", "12 PM". A listed start like "7-9 PM" or "noon" reads
    # as no time, so that event merges only with all-day items; add forms if they show up.
    m = re.fullmatch(r"\s*(\d{1,2})(?::(\d\d))?\s*([AP])\.?M\.?\s*", text or "", re.I)
    return m and time(int(m[1]) % 12 + (12 if m[3].upper() == "P" else 0), int(m[2] or 0))


def place_of(place, poster, town=None, home=HOME):
    """(entry id, whether the place line named it): the Place where.py finds in the town the place is in, else
    the poster's own (its picture stands in)."""
    w = wheres(home).where(place, town, (names().get(place_key(poster)) or [None])[0])
    return w["place"], w["named"]


def where(place, poster, town=None, home=HOME):
    """The registry place an event is at. A listing with no place is at its poster's own: the
    sisters' calendar names none, the campus calendar says Saint Benedict's Monastery, one of
    their names (2026-10-21). A place the registry doesn't know gives None."""
    entry, found = place_of(place, poster, town, home)
    return entry if found or not words(place, PLACE_STOP) else None


def listed_facts(row, home=HOME):
    day = date.fromisoformat(str(row["event_date"])[:10])
    t = None if row.get("all_day") else parse_clock(row.get("start_time"))
    poster = lister(row)
    place = meets_at(tidy_place(row.get("location"), home), poster, tidy_title(row["title"], poster), home)
    return {"day": day, "last": event_days(row)[1], "at": t and datetime.combine(day, t), "place": words(place, PLACE_STOP),
            "entry": where(place, poster, home=home), "title": words(tidy_title(row["title"], poster, event=not is_game(row))), **place_facts(place, poster),
            "own_id": real_uid(row.get("source_uid")), "game": is_game(row), "sport": bool(row.get("sport")), "poster": poster.strip(),
            "followers": row.get("followers_only") is True, "activity": (row.get("activity_name") or "").strip(),
            "league_meet": str(row.get("source_uid") or "").startswith("mshsl:meet:")}


def show_from(day, size, signup_by):
    """The event-lead-time rule (sources/CONTEXT.md, Lead time)."""
    shown = day - timedelta(LEAD[size])
    if signup_by and shown > signup_by - timedelta(7):
        bigger = [day - timedelta(n) for n in sorted(LEAD.values()) if n > LEAD[size]]
        shown = next((d for d in bigger if d <= signup_by - timedelta(7)), signup_by - timedelta(7))
    return shown


# A title that names nothing (smooth-mornings 12): Apollo's Bound schedule gave a nameless Willmar JV meet as "Time TBA".
PLACEHOLDER = re.compile(r"\s*(?:(?:time|date|place|event)\s+)?(?:tba|tbd|to be (?:announced|determined))\W*", re.I)


def skip_reason(it, town):
    """Why an item can't be used, or None. Items are model output: one bad item is skipped,
    never the whole morning."""
    if not isinstance(it, dict):
        return "invalid: not a JSON object"
    for k in ("title", "source_name", "source_url"):
        if not isinstance(it.get(k), str) or not it[k].strip():
            return f"invalid: no {k}"
    if PLACEHOLDER.fullmatch(it["title"]):
        return f"invalid: the title {it['title'].strip()!r} names nothing"
    for k in ("kind", "trust", "area", "start", "end", "place", "town", "blurb", "size",
              "signup_by", "interest", "category", "activity_team", "activity_name", "shows_from"):
        if it.get(k) is not None and not isinstance(it[k], str):
            return f"invalid: {k} must be text"
    for k in ("closed", "followers_only"):
        if it.get(k) not in (None, True, False):
            return f"invalid: {k} must be true or false"
    if it.get("kind") not in ("event", "news"):
        return "invalid: kind must be event or news"
    if it.get("trust") not in TRUST:
        return "invalid: trust must be official or secondhand"
    if it.get("area") not in AREAS:
        return "invalid: area must be town, campus, game, announced, area or outside"
    # ponytail: "campus" and "game" are the reader's or judge's word; nothing here checks
    # CSB/SJU or the 20 miles. read_events.py's NEARBY venues decide the league's games.
    if it["area"] == "outside":
        return f"outside the area ({it.get('town') or 'no town'})"
    if outlet(it["source_name"]):
        spot = outlet_place(it, town)
        if not spot:
            return f"outside the area ({it.get('town') or 'no town'} is not within {town.get('area_miles')} miles)"
        if spot != HOME_NEWS and it["kind"] != "news":
            return f"outside the area (an outlet's Event in {spot}: Events come from the places themselves)"
        return None
    if it["area"] == "area":
        return f"outside the area ({it['source_name']} is no news outlet: Area news comes from outlets only)"
    zips = set(re.findall(r"\b(5\d{4})\b", it.get("place") or ""))
    if it["area"] == "town" and (it.get("town") and town_key(it["town"]) != town_key(town["label"])
                                 or zips and not zips & set(town["zips"])):
        return f"outside the area (marked town, but in {it.get('town')} {' '.join(sorted(zips))})".replace(" )", ")")
    # A place from another town kept only for what it holds at this town's places (`home_only`, sources/README.md): the
    # rest it posts is outside, its own building included (the Stearns History Museum's St. Cloud escape room and its
    # Gingerbread day at a St. Cloud museum; BP app data-audit 04, Jesse 2026-12-05). The venue alone is looked up: the
    # judge gave Bad Habit Brewing the museum's town (Hops and History, Nov 19).
    poster = (names().get(place_key(it["source_name"])) or [None])[0]
    if it["area"] == "announced" and poster in home_only() \
            and place_of((it.get("place") or "").split(",")[0], it["source_name"], None, town["label"])[0] == poster:
        return f"outside the area ({it['source_name']} counts only at its town's places)"
    return None


def home_only():
    return {e["id"] for e in entries() if e.get("home_only") is True}


def when(start, all_day=False):
    """(local day, local naive datetime or None for all day) from the contract's start."""
    if all_day or re.fullmatch(r"\d{4}-\d\d-\d\d", start):
        return date.fromisoformat(start[:10]), None
    return local(start).date(), local(start).replace(tzinfo=None)


# Chicago's two offsets. The judge writes one by hand beside the clock it read off the page, and can write the other half
# of the year's: the Lions Club's "6 pm" of Mar 16, 2027 came as 18:00-06:00, and was written 7 PM (BP app
# watch-every-place 43). The clock is right, so it is kept.
CHICAGO = {timedelta(hours=-5), timedelta(hours=-6)}


def local(stamp):
    dt = datetime.fromisoformat(stamp)
    if dt.tzinfo is None:
        raise ValueError(f"{stamp!r} needs an offset")
    return dt.replace(tzinfo=LOCAL) if dt.utcoffset() in CHICAGO else dt.astimezone(LOCAL)


_ENTRIES = _NAMES = _PLACES = _PERSON_PAGES = _AKA = _NEWSROOMS = _OUTLETS = _PAYWALLS = None
_HOMES = {}


def entries():
    global _ENTRIES
    if _ENTRIES is None:
        _ENTRIES = registry.load(Path(__file__).resolve().parents[2])[0]
    return _ENTRIES


def person_page(url, source_name=None):
    """The page a person opens for a link: a source whose url is data a page loads (La Playette's event list, Tix.com's
    JSON) names that page as its `page`, and the Website button opens it, never the data (watch-every-place 51). The
    front page of a site none of `source_name`'s pages are on is no link of its own: a model wrote "badhabitbrewing.com",
    which does not exist, for Bad Habit's calendar (BP app town-data-loop, 2026-12-25); its first page opens instead."""
    global _PERSON_PAGES
    if _PERSON_PAGES is None:
        _PERSON_PAGES = {s["url"]: s["page"] for e in entries() for s in e.get("sources") or []
                         if s.get("page") and s.get("url")}
    url = url.strip()
    u, name = urlsplit(url), (source_name or "").strip().lower()
    host = link_key(url)
    # A bare name.tld only: a subdomain can be a page of its own ("better-with-age-2027.eventbrite.com").
    if name and u.path in ("", "/") and not u.query and host.count(".") == 1:
        mine = next((e.get("sources") or [] for e in entries()
                     if name in {n.strip().lower() for n in [e["_name"], *(e.get("aka") or [])]}), [])
        sites = {link_key(v).split("/")[0] for s in mine for v in s.values() if isinstance(v, str) and v.startswith("http")}
        page = next((s.get("page") or s["url"] for s in mine if s.get("url") and (s.get("kind") == "website" or s.get("page"))), None)
        if page and host not in sites:  # Stearns County's own home is its token_page: kept
            url = page
    return _PERSON_PAGES.get(url, url)


def newsroom(source_name):
    """Whether a News's poster is a Newsroom (BP app post-card 02): a registry entry marked `newsroom: yes` (a news outlet
    or a public office) under this name or one of its `aka`. Its News keeps the News card; anyone else's draws as a post."""
    global _NEWSROOMS
    if _NEWSROOMS is None:
        _NEWSROOMS = {n.strip().lower() for e in entries() if e.get("newsroom") is True for n in [e["_name"], *(e.get("aka") or [])]}
    return (source_name or "").strip().lower() in _NEWSROOMS


def _marked(key):
    return {n.strip().lower() for e in entries() if e.get(key) is True for n in [e["_name"], *(e.get("aka") or [])]}


def outlet(source_name):
    """Whether a poster is a news outlet (BP app area-news 02): a registry entry marked `outlet: yes` under this name or
    one of its `aka`, a newsroom that reports on the whole area (WJON, the Newsleaders). Its item's town decides what it
    is (outlet_place). A public office (the City, the Post Office) is a Newsroom and no outlet."""
    global _OUTLETS
    if _OUTLETS is None:
        _OUTLETS = _marked("outlet")
    return (source_name or "").strip().lower() in _OUTLETS


def paywalled(source_name):
    """An outlet whose stories may ask for a subscription (`paywall: yes`): they still show, after a free outlet's copy."""
    global _PAYWALLS
    if _PAYWALLS is None:
        _PAYWALLS = _marked("paywall")
    return (source_name or "").strip().lower() in _PAYWALLS


HOME_NEWS = "home"  # outlet_place's answer for the Town itself


def _area_key(name):
    """An area's name to compare: "the Central MN" and "Central Minnesota" are one."""
    words = re.sub(r"[^a-z ]", "", (name or "").lower().replace("saint", "st")).split()
    return " ".join("minnesota" if w == "mn" else w for w in words if w != "the")


def outlet_place(it, town):
    """Where an outlet's item happens, for the Town's feed: HOME_NEWS (the Town itself, or a CSB or SJU story), the
    name of a town within the town file's `area_miles` or of an area that holds the Town, as the town file spells it,
    or None (anywhere else). The item's `town` decides: the judge's `area` word only says `campus`."""
    said = it.get("town") or ""
    if it.get("area") == "campus" or town_key(said) == town_key(town["label"]) or not said.strip() and it.get("area") == "town":
        return HOME_NEWS
    near = {town_key(t): t for t in town.get("area_towns") or []}
    regions = {_area_key(t): t for t in town.get("area_regions") or []}
    return regions.get(_area_key(said)) or (near.get(town_key(said)) if town_key(said) else None)


def aka(entry):
    """The other names a registry place goes by."""
    global _AKA
    if _AKA is None:
        _AKA = {e["id"]: e.get("aka") or [] for e in entries()}
    return _AKA.get(entry) or []


def names():
    """The registry's place names, read once: each name -> every entry answering to it."""
    global _NAMES
    if _NAMES is None:
        _NAMES = places_at.names_index(entries())
    return _NAMES


def wheres(home):
    """where.Where for the town labelled `home`, read once; with no home town for a label no town file has."""
    if home not in _HOMES:
        _HOMES[home] = Where(entries(), next((t for t in TOWNS.values() if t["label"] == home), None))
    return _HOMES[home]


def places():
    """Each place name -> its entry (the first answering to it): every event is tagged with where it happens."""
    global _PLACES
    if _PLACES is None:
        _PLACES = {key: ids[0] for key, ids in names().items()}
    return _PLACES


FROM_AWAY = "no team from here: "  # how a skipped game's reason starts; the morning report counts and names them


def event_of(it, today, interests, home, notes, titles=None, teams=None, made=None):
    try:
        day, at = when(it.get("start") or "", it.get("all_day"))
        right = at and WRONG_TIMES.get((str(it.get("source_uid") or ""), at.isoformat(timespec="minutes")))
        if right:
            it, sent = {**it, **right}, clock(at)
            day, at = when(it["start"])
            notes.append(f"time kept: {it['title']!r} on {day} is {clock(at)}, its source sends {sent} again (wrong_times)")
        until = it.get("end") or ""
        if re.fullmatch(r"\d{4}-\d\d-\d\d", until):
            # A run over days gives its last day (the kiln, Oct 16 to 25; Festival of Cultures,
            # Nov 9 to 14): it lasts until the midnight after, so the Town feed keeps it that long.
            last = date.fromisoformat(until)
            end = datetime.combine(last + timedelta(1), time(), LOCAL) if last > day else None
        else:
            end = None if at is None or not until else local(until)
            if end and (end.time() == time(23, 59) or end.replace(tzinfo=None) <= at):
                end = None  # a calendar's "until 11:59 PM", or an end at its start, is how it says no end time
        signup = it.get("signup_by") and date.fromisoformat(it["signup_by"])
    except ValueError as e:
        return None, f"invalid: unreadable date ({e})"
    if day < today:
        return None, "past"
    size = it.get("size")
    if size not in LEAD:
        notes.append(f"size {size!r} unknown for {it['title']!r}: sized everyday")
        size = "everyday"
    interest = it.get("interest")
    if interest is not None and interest not in interests:
        notes.append(f"interest {interest!r} is not on the list ({it['title']!r}): left empty")
        interest = None
    place = without_town_start(it.get("place"), it.get("town") or home)
    title, place = own_day(tidy_title(it["title"], it["source_name"], event=not is_game(it)), day), tidy_place(place, home)
    title = (titles or {}).get(title, title)
    # A game goes in only when a school or club we cover plays in it, whichever source lists it (Jesse, 2026-12-29, BP app
    # watch-every-place 77): one the registry reads, or a team with a page in the app.
    game = game_of(it, title)
    if game and not ours([team_name(t) for t in game["teams"]]) and not any(
            f and f[0] in getattr(teams, "local", ()) for f in (team_of(t, teams or {}, False, {}) for t in game["teams"])):
        return None, f"{FROM_AWAY}{title}, {day:%b} {day.day}"
    # The judge once read Sunny Mary Meadow's "Market at the Meadow" as its own place (BP app backlog 66). A place line
    # of the title's words only, naming no Place but the poster's own, is no place: a re-read keeps the stored one, a
    # new Event is its poster's.
    named, found = place_of(place, it["source_name"], it.get("town"), home)
    if words(place, PLACE_STOP) and words(place, PLACE_STOP) == words(title, PLACE_STOP) \
            and (not found or named == place_of("", it["source_name"], None, home)[0]):
        notes.append(f"place is the title, dropped: {place!r}")
        place = ""
    place = meets_at(place, it["source_name"], title, home)
    # A `home_only` place's day at one of the home town's Places: its venue is looked up by name first, then in the
    # judge's town, which can be the poster's own (Hops and History, Nov 19: "Bad Habit Brewing, St. Cloud").
    if it["area"] == "announced" and (names().get(place_key(it["source_name"])) or [None])[0] in home_only() \
            and place_of(place, it["source_name"], None, home)[1]:
        it = dict(it, town=None)
    # True, False when its source says sign-ups are open (the catalog does), else None: it says nothing either way.
    closed = True if it.get("closed") is True or signup and signup < today else False if it.get("closed") is False else None
    shows = show_from(day, size, None if closed else signup)
    is_online = online(it["title"], place)
    # ponytail: a source with no ids of its own gets one from the start and title, so when its
    # page moves an event to another day the moved one is added and the old one stays. Fix
    # by reading a whole page's events as a set when sources like that start moving dates.
    # The id comes from the title as the source wrote it, so rewording never orphans a row.
    entry, found = place_of(place, it["source_name"], it.get("town"), home)
    # Only a school's own people can go (judge.md `followers_only`): its school's followers see it (BP app backlog 81).
    school = it.get("activity_team") or \
        (it.get("followers_only") is True and (teams or {}).get(team_key(it["source_name"]))) or None
    if it.get("followers_only") is True and not school:
        notes.append(f"nobody sees {it['title']!r}: only its school's people can go, and {it['source_name']!r} is no school to follow")
    if place and not found and not is_online:
        notes.append(f"place not in the registry: {place!r} ({it['source_name']}'s picture stands in)")
    uid = str(it.get("source_uid") or "").strip() or \
        f"page:{day}{at.strftime('T%H%M') if at else ''}:{'-'.join(sorted(words(it['title'])))}"
    row = {"status": None, "title": title, "event_date": day.isoformat(),
           "start_time": at and clock(at), "end_at": end and end.isoformat(), "all_day": at is None,
           "location": "Online" if is_online else place_line(place, it.get("town") or home, home),
           "description": clip(it.get("blurb"), ABOUT_MAX) or None, "price": clip(it.get("price"), PRICE_MAX) or None,
           "ages": ages_of(it.get("ages")),
           # The last day to sign up, as its source says it: the Event page's line under the price (watch-every-place 51).
           "signup_by": signup.isoformat() if signup else None,
           "gender": gender_of(it.get("gender")),
           "source_name": it["source_name"].strip(), "source_url": person_page(it["source_url"], it["source_name"]),
           "source_uid": uid, "category": interest, "shows_from": shows.isoformat(),
           "place_entry_id": entry, "sport": None, "team_ids": None, "team_names": None, "team_shorts": None,
           "occasion": None, "followers_only": it.get("followers_only") is True, "activity_team": school,
           "activity_name": it.get("activity_name"),
           "meet_teams": sorted({t for t in it.get("meet_teams") or [] if isinstance(t, str) and t}) or None,
           # The places it was made with (town-feed 58): social.collabs, never the host's own, 2 at most.
           "collab_entry_ids": [c for c in it.get("collabs") or [] if isinstance(c, str) and c][:2],
           "source_words": it.get("source_words") if isinstance(it.get("source_words"), str) else None}
    if game:
        # A name from a schedule can make a team; the judge's stays a normal card until someone adds it.
        may_make = str(it.get("source_uid") or "").startswith(("mshsl:", "bound:")) or row["source_name"] in CAMPUS_CALENDARS
        found = [(team_id(t), t, False) if teams is None else team_of(t, teams, may_make, made) for t in game["teams"]]
        for t, f in zip(game["teams"], found):
            if not f:
                notes.append(f"who is this: {t!r} ({title!r}) is no team's name, so a normal card until it's added")
            elif f[2]:
                notes.append(f"new team: {f[1]!r} ({title!r})")
        if all(found):
            row.update(sport=game["sport"], team_ids=[f[0] for f in found], team_names=[f[1] for f in found],
                       team_shorts=[team_short(f[1]) for f in found], occasion=game["occasion"])
    facts = {"day": day, "last": end.date() if end else day, "at": at, "place": words(place, PLACE_STOP), "entry": where(place, it["source_name"], it.get("town"), home),
             "title": words(title), **place_facts(place, it["source_name"]), "own_id": real_uid(uid),
             "game": bool(game) or is_game(row), "sport": bool(row["sport"] or game), "poster": it["source_name"].strip(),
             "followers": it.get("followers_only") is True, "activity": (it.get("activity_name") or "").strip(),
             "league_meet": uid.startswith("mshsl:meet:")}
    # Who puts it on, when its listing says another than the calendar it is on (who_hosts).
    return {"row": row, "facts": facts, "closed": closed, "says": says_host(it), "marked": it.get("marked_host"),
            "own": it.get("own_calendar") is True}, None


# How long the Town feed shows a News (town_feed.sql's `news`): a week, or to its date, up to a month.
NEWS_DAYS, NEWS_MOST = 7, 30
_MONTHS = "january february march april may june july august september october november december".split()
_MONTH = r"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?"
_TO = r"\b(through|thru|until|till|ends?|ending|expires?|by|before)\s+(?:\w+day,?\s+)?(?:the\s+)?"
_ON_A_DAY = re.compile(_TO + _MONTH + r"\s+(\d{1,2})(?:st|nd|rd|th)?\b(?:,?\s+(\d{4}))?", re.I)
# Days listed or run together, the last one ending it: "Nov. 26-27 and 29", "Nov 3 to Dec 22", "Dec 24, 25, Jan 1".
_DAYS = re.compile(r"\b" + _MONTH + r"\s+\d{1,2}(?:st|nd|rd|th)?(?:\s*(?:,|-|–|—|&|and|to)\s*(?:" + _MONTH
                   + r"\s+)?\d{1,2}(?:st|nd|rd|th)?\b(?!:|\s*[ap]\.?m\b))+", re.I)
_ONE_DAY = re.compile(r"(?:\b" + _MONTH + r"\s+)?\b(\d{1,2})", re.I)
_ON_NUMBERS = re.compile(_TO + r"(\d{1,2})/(\d{1,2})\b(?:/(\d{2,4}))?", re.I)
_A_MONTH = re.compile(r"\b(?:(?:through|thru|until|till)(?: the end of)?|all(?: of)?|(?:by|before) the end of)\s+(" + "|".join(_MONTHS) + r")\b(?!\.?\s+\d)", re.I)
_YEAR_END = re.compile(r"\b(?:end of (?:the |this )?year|year[- ]end)\b", re.I)
_MONTH_END = re.compile(r"\b(?:end of (?:the |this )?month|all month)\b", re.I)
_TODAY = re.compile(r"\b(?:today|tonight|this (?:morning|afternoon|evening))\b", re.I)
_TOMORROW = re.compile(r"\btomorrow\b", re.I)
_WEEKEND = re.compile(r"\bthis weekend\b", re.I)
_A_DAY = re.compile(r"\b" + _MONTH + r"\s+(\d{1,2})(?:st|nd|rd|th)?\b(?!:|\s*[ap]\.?m\b)", re.I)
# Words that say something goes on from that day, or only ask a neighbour to act: neither is a last day
_GOES_ON = re.compile(r"\b(?:start\w*|beg[iu]n\w*|launch\w*|after|from|since|as of)\b"
                      r"|\b(?:sign(?:ing)? up|enroll?|register|order|book|call|apply|join|donate|stop (?:in|by)|visit|announced?|released?|named)\b[^.;:]{0,20}\btoday\b", re.I)
# A holiday's name is its day (BP app backlog 140) in "through Christmas Eve", in "last-minute Christmas gifts" (over the day
# before), and in a News whose title gives the holiday's hours. Any other News that names one ("Christmas concert online",
# "New Year's classes") keeps its week, and so do hours that run longer than the day (_LONGER).
_HOLIDAY = r"(?:thanksgiving(?:\s+day)?|(?:(?:christ|x)mas|new year['’]?s?['’]?)(?:\s+day|\s+eve(?:\s*(?:,|and|&)\s*day)?)?)(?![\w'’])"
_IS_HOLIDAY = re.compile(r"\b" + _HOLIDAY, re.I)
_TO_HOLIDAY = re.compile(r"\b(through|thru|(?<!days )(?<!weeks )(?<!left )(?:until|till))\s+(" + _HOLIDAY + r")(?!\s+(?:week|break|season))", re.I)
_LAST_MINUTE = re.compile(r"\blast[- ]minute (?:christ|x)mas\b", re.I)
_HOLIDAY_HOURS = re.compile(_HOLIDAY + r"\s+hours\b|\b(?<!to )(?:closed|open)\s+(?:for\s+|on\s+)?" + _HOLIDAY
                            + r"(?!\s+(?!(?:and|at|from|until|till|noon)\b)[a-z])", re.I)
_LONGER = re.compile(r"\b(?:week|weekend|break|season|vacation|extended|winter|new hours|daily|every|next year|in january)\b", re.I)
_BACK = re.compile(r"\b(?:back|normal|regular|reopen\w*|return\w*|resum\w*)\b", re.I)
_WEEKDAY = re.compile(r"\b(mon|tue|wed|thu|fri|sat|sun)(?:s|nes|rs?|ur)?(?:day)?s?\b(?:,?\s+(\d{1,2})/(\d{1,2})\b)?", re.I)
# A day _holiday_hours can't place ("closed 12/24", "back the 28th", "NYE", "see you after the holidays")
_UNREAD = re.compile(r"\b\d{1,2}/\d{1,2}\b|\b\d{1,2}(?:st|nd|rd|th)\b|\bny[ed]\b", re.I)
_SEE_YOU = re.compile(r"\b(?:see you|open again|back)\b", re.I)
ROAD_DAYS = 2  # a road News with no day of its own: a storm's crashes are over long before a week is (BP app news 06)


def _nearest(month, day, today):
    """A day the words give with no year: the one closest to today, so "through Jan 5" in November is next year's
    and "through Oct 31" read in November is over."""
    days = []
    for year in (today.year - 1, today.year, today.year + 1):
        try:
            days.append(date(year, month, day))
        except ValueError:
            pass
    return min(days, key=lambda d: abs(d - today)) if days else None


def _month(name):
    return next(i + 1 for i, month in enumerate(_MONTHS) if month.startswith(name.lower()[:3]))


def _last_listed(words, today):
    """The last day of a list; a number that doesn't rise is an hour ("Nov 28, 9 to 4")."""
    month = day = 0
    for name, number in _ONE_DAY.findall(words):
        if not name and int(number) <= day:
            break
        month, day = _month(name) if name else month, int(number)
    return _nearest(month, day, today)


def _holiday(name, near):
    """The holiday's day closest to `near`: "Christmas" and "Christmas Eve and Day" are the 25th."""
    if name.lower().startswith("thanks"):
        return (first := date(near.year, 11, 22)) + timedelta((3 - first.weekday()) % 7)
    eve = name.lower().endswith("eve")
    return _nearest(12, 24 if eve else 25, near) if "mas" in name.lower() else _nearest(*((12, 31) if eve else (1, 1)), near)


def _holiday_hours(title, words, base):
    """[the last day] of a News whose title gives a holiday's hours: the last holiday it names, or a later day its words
    give ("Thanksgiving hours: Fri 6-2, Sun 9-2"), the day before a "back Monday". "Holiday hours" run from Thanksgiving
    on, so only Christmas or New Year's ends them. [] for any other News, and for hours with a day it can't place."""
    named = [_holiday(m[0], base) for m in _IS_HOLIDAY.finditer(words)]
    if not named or max(named) < base or _GOES_ON.search(words) or _LONGER.search(words) or not (
            _HOLIDAY_HOURS.search(title) or ("holiday hours" in title.lower() and max(named).month != 11)):
        return []
    if _UNREAD.search(_WEEKDAY.sub("", _A_DAY.sub("", words))):
        return []
    last = max(named)
    days = [last]
    for clause in re.split(r";|\.\s+(?=\D)", words):
        if (m := _SEE_YOU.search(clause)) and not (_A_DAY.search(clause, m.end()) or _WEEKDAY.search(clause, m.end())):
            return []
        for back, part in enumerate(_BACK.split(clause, maxsplit=1)):  # 0 its hours, 1 what comes after "back"
            days += [day - timedelta(back) for m in _A_DAY.finditer(part) if (day := _nearest(_month(m[1]), int(m[2]), base))]
            for m in _WEEKDAY.finditer(part):
                ahead = "mon tue wed thu fri sat sun".split().index(m[1].lower()) - last.weekday()
                day = _nearest(int(m[2]), int(m[3]), base) if m[2] else last + timedelta(ahead % 7 if back else max(0, ahead))
                if day and day > last:
                    days.append(day - timedelta(back))
    return [max(days)]


def _month_end(year, month):
    return (date(year + (month == 12), month % 12 + 1, 1)) - timedelta(1)


def news_end(it, today):
    """The last day a News is true: the judge's `end`, else a dated phrase in its title or blurb ("through Nov 29",
    "all November", "through the end of the year"; BP app town-feed 49). Words that give no date ("Tuesday through
    Thursday", "preschool through fifth-grade", "until the season ends") give none, and the story has its week, but for
    one whose card would read wrong the next day (BP app news 06, Jesse, 2026-12-28): "today" ends on the day it was posted
    (`posted`, else `today`), "tomorrow" the day after, "this weekend" that Sunday, and a day it names within the week
    ("Donuts Sunday, Dec 20") is its last. Not one with a `start`, whose day news_times goes by, nor words that go on from
    then (_GOES_ON: "hours start Dec 22", "sign up today"). Of several last days the latest counts ("Closed Dec 25-26 and
    Jan 1-2"), and a holiday's hours end with the holiday (_holiday_hours; BP app backlog 140)."""
    if isinstance(it.get("end"), str):
        try:
            return when(it["end"], it.get("all_day"))[0]
        except ValueError:
            pass
    title = it.get("title") or ""
    words = f"{title}. {it.get('blurb') or ''}"
    base = local(it["posted"]).date() if it.get("posted") else today
    hours = _holiday_hours(title, words, base)
    # a holiday already past when the News was posted is a look back ("ran through Christmas Eve"), not its last day
    words = _TO_HOLIDAY.sub(lambda m: f"{m[1]} {d:%b %d}" if (d := _holiday(m[2], base)) >= base else m[0], words)
    # "before" ends the day before; a day no month has ("through Nov 45") is none
    ends = lambda m, month, near: (day := _nearest(month, int(m[3]), near)) and day - timedelta(m[1].lower() == "before")
    last = ([ends(m, _month(m[2]), today if not m[4] else date(int(m[4]), 7, 1)) for m in _ON_A_DAY.finditer(words)]
            or [_last_listed(m[0], today) for m in _DAYS.finditer(words)]
            or [ends(m, int(m[2]), today) for m in _ON_NUMBERS.finditer(words) if 1 <= int(m[2]) <= 12])
    if last:
        return max([day for day in last if day] + hours, default=None)
    if m := _A_MONTH.search(words):
        if m[1] != "may":  # "all may come"; "all May" is the month
            month = _MONTHS.index(m[1].lower()) + 1
            return _month_end(today.year + (month < today.month - 6), month)
    if _YEAR_END.search(words):
        return date(today.year, 12, 31)
    if _MONTH_END.search(words):
        return _month_end(today.year, today.month)
    named = [d for m in _A_DAY.finditer(words) if (d := _nearest(_month(m[1]), int(m[2]), base))]
    if hours and hours[0].isoformat() >= str(it.get("start") or "")[:10]:
        return hours[0]
    if it.get("start") or _GOES_ON.search(words):
        return None
    if _LAST_MINUTE.search(title):
        named.append(_nearest(12, 24, base))
    if named and base <= max(named) < base + timedelta(NEWS_DAYS):
        return max(named)
    if named:
        return None  # its own day is past or weeks off: "today" beside it is no clock to go by
    if _WEEKEND.search(words):
        return base + timedelta(6 - base.weekday())
    if _TOMORROW.search(words):
        return base + timedelta(1)
    if _TODAY.search(words):
        return base
    if it.get("category") == "road":
        return base + timedelta(ROAD_DAYS)
    return None


def news_last_day(row):
    """Its last day, else the day it is about when that isn't before the day it went up; None with neither."""
    if row.get("ends_on"):
        return date.fromisoformat(row["ends_on"][:10])
    if not row.get("starts_at"):
        return None
    day = local(row["starts_at"]).date()
    return day if day >= local(row.get("published_at") or row["created_at"]).date() else None


def news_times(row):
    """(the time a News shows, when it leaves), as the database's News card works them out (private.news_cards; the
    Town feed, Following and Liked read it). supabase/tests/news_cases.json holds the two to the same answers."""
    up = local(row.get("published_at") or row["created_at"])  # a closing that waits counts from when it goes up
    # Else from when the place posted it (town-feed 70).
    shows = min(up, local(row["posted_at"])) if row.get("posted_at") and up <= local(row["created_at"]) + timedelta(hours=1) else up
    last = news_last_day(row)
    # Days of 24 hours, as the database adds them, across a clock change too.
    after = lambda days: (shows.astimezone(timezone.utc) + timedelta(days)).astimezone(LOCAL)
    if last:
        return shows, min(after(NEWS_MOST), datetime.combine(last + timedelta(1), time(), LOCAL))
    # An ad that is true on any day stays the 30 (town-feed 108; Jesse, 2026-12-30).
    ad = row.get("importance") == 1 and row.get("category") == "business" and not row.get("starts_at") and row.get("team_ids") is None
    return shows, after(NEWS_MOST if ad else NEWS_DAYS)


def news_lasts_until(old):
    """How long a News in the app makes a new one its repeat: while the Town feed can still show it, and at least its
    week. "Winter gymnastics registration opens Nov 16" went up three times from Oct 24, a week apart (2026-11-06)."""
    shows, leaves = news_times(old)
    return max(shows + timedelta(NEWS_DAYS), leaves)


def news_of(it, interests, notes, today, titles=None):
    start = it.get("start")
    try:
        day, at = when(start, it.get("all_day")) if start else (None, None)
        shows = when(it["shows_from"], True)[0] if it.get("shows_from") else None
    except ValueError as e:
        return None, f"invalid: unreadable date ({e})"
    end = news_end(it, today)
    if end and end < today:
        return None, "past"  # "closing early today", read the next morning (BP app news 06)
    if shows and day and end and end < day:  # a closing's words saying "by Nov 20" can't end it before its day
        end = None
    interest = it.get("interest")
    if interest is not None and interest not in interests:
        notes.append(f"interest {interest!r} is not on the list ({it['title']!r}): left empty")
        interest = None
    url = clean_link(person_page(it["source_url"], it["source_name"]))
    title = tidy_title(it["title"], it["source_name"], event=False)
    short = (titles or {}).get(title)
    # A short title keeps the long one's numbers, initials and dates, so tomorrow's read of the same story, long
    # again, is still its repeat (repeat_of tells "SJU Athlete of the Week" from "CSB Athlete of the Week" by them).
    if short and marks(short, title) != marks(title, short):
        notes.append(f"short title {short!r} drops a number, initials or a date of {title!r}: kept as written")
        short = None
    return {"title": short or title, "blurb": (it.get("blurb") or "").strip() or None,
            "category": it.get("category") if it.get("category") in NEWS_CATEGORIES else "announcement",
            "source_name": it["source_name"].strip(), "source_url": url,
            # The board's tiers as the old curator wrote them: 1 the City, 1.5 Newsleaders.
            "tier": 1 if it["trust"] == "official" else 1.5, "status": None,
            "starts_at": day and (at or datetime.combine(day, time())).replace(tzinfo=LOCAL).isoformat(),
            "ends_on": end and end.isoformat(),
            "shows_from": shows and datetime.combine(shows, time()).replace(tzinfo=LOCAL).isoformat(),
            # Who it matches in the Town feed, and the place whose logo it shows (town-feed 35).
            "interests": [interest] if interest else None, "place_entry_id": where(None, it["source_name"]),
            "newsroom": newsroom(it["source_name"])}, None


TRACKING = re.compile(r"igsh|img_index|utm_.*|fbclid", re.I)


def clean_link(url):
    """A News link as it is saved and compared: without tracking (?igsh=, &img_index=, utm_...) and with
    Facebook's and Instagram's m. site as www., so one post shared two ways is one link."""
    u = urlsplit((url or "").strip())
    host = re.sub(r"^m\.(?=(facebook|instagram)\.com$)", "www.", u.netloc.lower())
    query = urlencode([(k, v) for k, v in parse_qsl(u.query, keep_blank_values=True) if not TRACKING.fullmatch(k)])
    return urlunsplit((u.scheme, host, u.path, query, u.fragment))


def same_link(a, b):
    return clean_link(a).rstrip("/") == clean_link(b).rstrip("/")


def link_key(url):
    """A link without its scheme, www. or m., query, fragment or trailing slash: "stjosephmn.gov/calendar.aspx"."""
    u = urlsplit((url or "").strip().lower())
    return (re.sub(r"^(www|m)\.", "", u.netloc) + u.path).rstrip("/")


_PAGES = None


def own_link(url):
    """Whether a News item's link is its own (a post's address, a feed item's link), so the same link
    from the same source again is a repeat (repeat_of). A site's home page, or a page the registry
    or the social watch reads, is the link of every News read from it: Stearns County gives its home
    page for all its news, Kennedy its calendar's ?cal_date=2026-11-01 for each day off in November.
    Those keep the title rule alone."""
    global _PAGES
    if _PAGES is None:
        root = Path(__file__).resolve().parents[2]
        social = [p["url"] for f in (root / "sources" / "social").glob("*.json") for p in json.loads(f.read_text())]
        _PAGES = {link_key(v) for e in registry.load(root)[0] for s in e.get("sources") or []
                  for v in s.values() if isinstance(v, str) and v.startswith("http")} | {link_key(u) for u in social}
    key = link_key(url)
    return "/" in key and key not in _PAGES


def mention(it, uid):
    return {"source_name": it["source_name"].strip(), "source_url": person_page(it["source_url"], it["source_name"]),
            "source_uid": uid, "trust": TRUST[it["trust"]], "sure": it.get("sure") is not False, "new": True}


def news_day(row):
    return row.get("starts_at") and local(row["starts_at"]).date()


def another_closing(n, old, now):
    """A closing on another day is another closing, however alike the titles: every "Holiday: City Offices Closed" has
    its own day, and "No School: Winter Break" was never written while it read as "No School: Thanksgiving Break"'s
    repeat (BP app town-feed 50). And one still waiting to go up can't swallow a post about another day."""
    waiting = old.get("shows_from") or (old.get("published_at") and local(old["published_at"]) > now)
    return (n.get("shows_from") or waiting) and news_day(n) != news_day(old)


WEEKLY = re.compile(r"\bof (?:the )?week\b", re.I)


def repeat_of(n, recent, today=None):
    """News already in the app from the same source this week with the same link of its own (own_link), whatever
    its title says: The North Table's brunch post (instagram.com/p/De3AnqRDaIV) was written twice on Oct 23 and
    24 under two wordings. Whoever posts it: CSB's and CSB Athletics' one Instagram post was two News on Nov 4 and 5.
    One the Town feed no longer shows counts too, whatever its status, for LINK_DAYS (news_in_db's `gone` rows):
    Kennedy's measles notice came back under a new short title 15 days on (BP app data-audit 02, NW-05). A landing
    page (legion.org/sweepstakes) can carry a different News next month, and this morning's News from one post fold
    into one instead (plan).
    Or News already in the app from the same place this week, under much the same title
    (Flour & Flower's Thanksgiving orders went up three times in three days, 2026-10-26).
    The place's own name doesn't count, and two shared words at least: "Flavor of the Week:
    Malt Amore" is not last week's "Flavor of the Week: Pumpkin Pie". Or one title's words all
    inside the other's: The North Table's "Brunch Saturdays and Sundays" is its "Weekend brunch,
    gluten-free" (Oct 30); over Oct 14 to Nov 3 this joined only News Jesse took out. A different number or
    initials in both say it's another one: "I-94 eastbound: Crash" and "MN 23 westbound: Crash", "SJU
    Athlete of the Week" and "CSB Athlete of the Week"; in one title only they don't: "Gift Bag Donations for the VA" is
    "Legion needs gift bags" (BP app backlog 56). A date only one title gives doesn't:
    "Cloudy collection launches Oct 25" is the "Comfort With a Chance of Cloudy collection"
    launching that Sunday; two different dates ("Closed Oct 24", "Closed Oct 31") do. Capitals and
    hyphens don't either: White Peony's "Build-your-own boo basket", "Build-your-own BOO baskets" and
    "Build Your Own Boo Baskets" were one offer posted three times (Oct 26 and 27). Weekdays and words
    like free and new say nothing of which offer: "FREE coffee Friday" is not "Free cookie Friday"."""
    stop = STOP | FILLER
    now, linked = datetime.now(LOCAL), own_link(n["source_url"])
    for old in recent:
        if another_closing(n, old, now):
            continue
        if linked and same_link(old.get("source_url"), n["source_url"]) and (old.get("gone") or (
                old.get("status") == "published" and old.get("created_at") and now < news_lasts_until(old))):
            return old
        if old.get("gone"):
            continue
        if (old.get("place_entry_id") or old["source_name"]) != (n["place_entry_id"] or n["source_name"]):
            continue
        (theirs_marks, their_days), (my_marks, my_days) = marks(old["title"], n["title"]), marks(n["title"], old["title"])
        if (theirs_marks and my_marks and theirs_marks != my_marks) or (their_days and my_days and their_days != my_days):
            continue
        mine, theirs = word_forms(words(DAY.sub(" ", joined(n["title"], old["title"])), stop) - words(n["source_name"]),
                                  words(DAY.sub(" ", joined(old["title"], n["title"])), stop) - words(old["source_name"]))
        shared = mine & theirs
        # A week's pick 5 days on or more is the next week's, unless it names the same one in the same words:
        # "CSB Athlete of the Week and MIAC All-Playoff Team" and "Morris is CSB Athlete of the Week" 5 days later
        # (BP app backlog 56), but "Flavor of the Week: Malt Amore" and "Malt Amore Flavor of the Week" (Oct 26, Nov 2).
        if WEEKLY.search(f"{n['title']} {old['title']}") and mine != theirs and old.get("created_at") and \
                (today or now.date()) - local(old["created_at"]).date() >= timedelta(5):
            continue
        if mine and theirs and (mine <= theirs or theirs <= mine
                                or len(shared) >= 2 and len(shared) >= 2 / 3 * min(len(mine), len(theirs))):
            return old
    return None


# Words every event title may carry, which tell nothing of which one: "Birthday Day" is the birthday.
EVENT_FILLER = set("day days night nights week weekend event".split())
CHANGED = re.compile(r"\b(cancel+ed|cancel+ations?|postponed|moved|rescheduled|called off|clos(?:ed|ures?|ing)|"
                     r"sold out|new (?:time|date|place)|rain date|weather|parking|detours?)\b", re.I)


def event_told(n, events, today):
    """The Event from a News's own place, on in the News's days, that tells the same thing, or None (BP app
    watch-every-place 35): Mission Nutrition's daily-read page made the Event "Mission Nutrition Birthday Day" (Nov 19),
    then the News "Scratch-Off Week" ("Birthday celebration, Nov 16 to 22"). A match only puts the pair to the model
    (out["ask"]): a News may add facts to its Event. Only a News that names its days (a start or
    an end; from today when it has no start), and an Event still to come after today: an undated post sharing a word
    ("Soft pink" and "Pink Friday") or a game's result posted that day is not one, and news of a change (cancelled,
    moved, road closures, sold out, a rain date, parking) is news. The same thing: at least half the Event's title words, the hosts' names and EVENT_FILLER aside, are
    in the News's title or blurb. Any status: a copy taken out stays out. The rest is the model's (told)."""
    if not (n.get("starts_at") or n.get("ends_on")) or CHANGED.search(f"{n['title']} {n.get('blurb') or ''}"):
        return None
    first = news_day(n) or today
    last = date.fromisoformat(n["ends_on"][:10]) if n.get("ends_on") else first
    host = words(n["source_name"])
    said = words(f"{n['title']} {n.get('blurb') or ''}", STOP | FILLER) - host
    for ev in events:
        if not ev.get("event_date") or not same_host(ev, n):
            continue
        start, end = event_days(ev)
        if end < today or end < first or start > last:
            continue
        theirs, mine = word_forms(words(ev["title"], STOP | FILLER | EVENT_FILLER) - host - words(ev["source_name"]), said)
        if theirs and 2 * len(theirs & mine) >= len(theirs):
            return ev
    return None


def events_read(items, town):
    """This read's own Events as told() and event_told() read rows: a News and the Event made from one post meet here."""
    out = []
    for it in items:
        if skip_reason(it, town) or it.get("kind") != "event" or it.get("game") or not it.get("start"):
            continue
        try:
            first = when(it["start"], it.get("all_day"))[0]
            last = when(it["end"], it.get("all_day"))[0] if it.get("end") else None
        except ValueError:
            continue
        out.append({"title": tidy_title(it["title"], it["source_name"]), "event_date": first.isoformat(),
                    "end_at": last and last > first and datetime.combine(last + timedelta(1), time(), LOCAL).isoformat(),
                    "source_name": it["source_name"].strip(), "place_entry_id": where(None, it["source_name"])})
    return out


def word_forms(a, b):
    """Two titles' words with plurals as one ("hours" is "hour") and "pre" off a word the other title has
    without it: Flour & Flower's "Thanksgiving pre-orders" is its "Thanksgiving orders open" (Nov 2)."""
    a, b = ({w[:-1] if len(w) > 3 and w.endswith("s") and not w.endswith("ss") else w for w in s} for s in (a, b))
    return ({w[3:] if w.startswith("pre") and w[3:] in other else w for w in s} for s, other in ((a, b), (b, a)))


FILLER = set("is are our your its this now free new".split()) | {
    d + s for d in "monday tuesday wednesday thursday friday saturday sunday".split() for s in ("", "s")}
DAY = re.compile(r"\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\.? \d{1,2}(?:st|nd|rd|th)?\b", re.I)


def marks(title, other=""):
    """A title's numbers and initials ("94", "SJU"), the words that tell one from another,
    and apart from them the dates it names ("Oct 25"). A word in capitals that `other` has too, in any
    letters, is the same word shouted, not initials: "BOO baskets" and "Boo Baskets". "MN" tells nothing:
    "Central MN" is only where, and a road keeps its number ("MN 23")."""
    days = {d.lower().replace(".", "") for d in DAY.findall(title or "")}
    theirs = set(re.findall(r"[a-z]+", (other or "").lower()))
    return {m for m in re.findall(r"\b(?:\d+|[A-Z]{2,})\b", DAY.sub(" ", title or ""))
            if m != "MN" and not (m.isalpha() and m.lower() in theirs)}, days


HYPHENED = re.compile(r"[A-Za-z]+(?:-[A-Za-z]+)+")


def joined(title, other):
    """Words a hyphen joins in either title are one word in both: "Build Your Own" is "Build-your-own"
    (words() already makes that "buildyourown"). Words joined in neither stay apart, so "Two-for-one apps"
    and "Two-for-one drinks" share one word, not three."""
    for compound in HYPHENED.findall(title or "") + HYPHENED.findall(other or ""):
        parts = compound.split("-")
        title = re.sub(r"\b" + r"[\s-]+".join(map(re.escape, parts)) + r"\b", "".join(parts), title, flags=re.I)
    return title


REPEAT_DAYS, REPEAT_AHEAD, REPEAT_MOST, REPEAT_BATCH = 14, 30, 30, 4
# How far back told() reads News, and the title words another host's row shares with a News to sit under it (Jesse,
# 2026-12-28, BP app news 06): Stencel's All-America was told again 34 days on, and St. Cloud LIVE told SJU's Feeney award.
NEWS_BACK, OTHERS_SHARE = 60, 2
REPEAT_MODEL = Path(__file__).resolve().parents[1] / "models" / "repeat.md"


def same_host(a, b):
    """Two rows from one place: the same source, or the same registry place."""
    return bool(({a.get("source_name"), a.get("place_entry_id")} - {None})
                & ({b.get("source_name"), b.get("place_entry_id")} - {None}))


def news_written(row, today):
    """The day a News went up (this morning's own have no stamp yet)."""
    stamp = row.get("published_at") or row.get("created_at")
    return local(stamp).date() if stamp else today


def still_told(old, today):
    """Whether news_told() and the word rules (repeat_of) read a place's News: written in the last REPEAT_DAYS whatever its status, or published and still
    in the Town feed. Granite City Gymnastics' "Spring gymnastics signup Feb 15" (Nov 30, showing to Dec 30) went up
    again 17 days on as "Spring gymnastics opens Feb 15" (BP app learning-loops, ledger 421)."""
    return news_written(old, today) >= today - timedelta(REPEAT_DAYS) or (
        old.get("status") == "published" and bool(old.get("created_at"))
        and datetime.combine(today, time(), LOCAL) < news_lasts_until(old))


def event_days(row):
    """(first day, last day). A run's end_at is the midnight after its last day (event_of), so a minute before it."""
    first = date.fromisoformat(str(row["event_date"])[:10])
    last = (local(row["end_at"]) - timedelta(minutes=1)).date() if row.get("end_at") else first
    return first, max(first, last)


def told(n, history, today):
    """What a new News may repeat (BP app smooth-mornings 16): its place's News of the last NEWS_BACK days whatever their
    status, so a take-out stands, newest first; then its Events running from REPEAT_DAYS ago to REPEAT_AHEAD days ahead,
    rejected ones too, nearest first; and any other host's of either that shares OTHERS_SHARE title words with it (BP app
    news 06), an outlet's News beside every Newsroom's sharing one (area-news 02). REPEAT_MOST at most."""
    news, events = [], []
    mine = stems(n["title"], n["source_name"])
    wide = outlet(n["source_name"])
    for old in history:
        # One story from several outlets is one News (BP app area-news 02): an outlet's is read beside every Newsroom's
        # News that shares a title word with it (WJON's, KNSI's and St. Cloud LIVE's "data center moratorium").
        shared = len(mine & stems(old["title"], old["source_name"]))
        if old is n or not (same_host(old, n) or shared >= OTHERS_SHARE
                            or wide and old.get("newsroom") and not old.get("event_date") and shared):
            continue
        if old.get("event_date"):
            first, last = event_days(old)
            if last >= today - timedelta(REPEAT_DAYS) and first <= today + timedelta(REPEAT_AHEAD):
                events.append(old)
        elif news_written(old, today) >= today - timedelta(NEWS_BACK):
            news.append(old)
    # The likeliest first: most title words shared (cut to four letters, so "closes" meets "closing"), then the
    # newest News and the nearest Event; News before Events at a tie. A model reading 30 rows finds a match up top.
    news.sort(key=lambda r: news_written(r, today), reverse=True)
    events.sort(key=lambda r: abs((event_days(r)[0] - today).days))
    return sorted(news + events, key=lambda r: -len(mine & stems(r["title"], r["source_name"])))[:REPEAT_MOST]


def news_told(row, history, today):
    """Its host's live News a new Event may tell again (BP app backlog 79): Sunny Mary Meadow's Instagram post made the
    Event "Flower subscription sale" a day after its Facebook post was the News "flower subscriptions". Published, still
    told (still_told), no news of a change (CHANGED: "Willing Hands cancelled Nov 25" is not the meeting), and at least
    half the Event's title words, the host's name and EVENT_FILLER aside, in the News's title. Two at most, most shared first.
    Only a News with its id: the model's yes may take it out (hide_news)."""
    host = words(row["source_name"])
    mine = words(row["title"], STOP | FILLER | EVENT_FILLER) - host
    out = []
    for n in history:
        if n.get("event_date") or not n.get("id") or n.get("status") != "published" or not same_host(n, row) \
                or not still_told(n, today) or CHANGED.search(f"{n['title']} {n.get('blurb') or ''}"):
            continue
        theirs, said = word_forms(mine, words(n["title"], STOP | FILLER) - host - words(n["source_name"]))
        if theirs and 2 * len(theirs & said) >= len(theirs):
            out.append((len(theirs & said), n))
    return [n for _, n in sorted(out, key=lambda x: -x[0])][:2]


def stems(title, host=""):
    return {w[:4] for w in words(title, STOP | FILLER) - words(host)}


def _short(text, n=150):
    text = " ".join(str(text or "").split())
    return text if len(text) <= n else text[:n].rsplit(" ", 1)[0] + "…"


def story_line(row, today, asker=None):
    """A row as its question shows it. Under a News a row from another poster ends with who posted it
    (BP app area-news 02); `asker` is the News asked about."""
    if asker and not same_host(row, asker):
        return story_line(row, today)[:-1] + f", from {row['source_name']}."
    if row.get("event_date"):
        first, last = event_days(row)
        days = f"{first:%b} {first.day}" + (f" to {last:%b} {last.day}" if last != first else "")
        return f"Event, {days}: {row['title']}. {_short(row.get('description'))}".rstrip(". ") + "."
    day = news_written(row, today)
    said = "goes up" if day > today else "written"  # a closing waiting for its week
    return f"News {said} {day:%b} {day.day}: {row['title']}. {_short(row.get('blurb'))}".rstrip(". ") + "."


def repeat_questions(asks, today, start=1):
    """The model's message (sources/models/repeat.md): each new News, numbered from `start`, over what its place
    has. At most REPEAT_BATCH News a message: Haiku given 8 of them at once answered most null, matches on row 1 too."""
    out = [f"Today is {today:%A, %b} {today.day}, {today.year}.\n"]
    for i, (n, candidates) in enumerate(asks, start):
        out.append(f"## News {i}, posted by {n['source_name']}: {n['title']}. {_short(n.get('blurb'), 300)}".rstrip(". ") + ".")
        out += [f"  {j}. {story_line(c, today, n)}" for j, c in enumerate(candidates, 1)]
        out.append("")
    return "\n".join(out)


def same_story(answer, asks):
    """The model's lines as {question number: the row it repeats, or None}; a number it made up, or one whose title
    it says back wrong, counts as None."""
    got = {}
    for line in (answer or "").splitlines():
        line = line.strip().strip(",")
        try:
            a = json.loads(line) if line.startswith("{") else None
        except ValueError:
            continue
        if not isinstance(a, dict) or not isinstance(a.get("news"), int) or not 1 <= a["news"] <= len(asks):
            continue
        cands, j = asks[a["news"] - 1][1], a.get("same_as")
        row = cands[j - 1] if isinstance(j, int) and not isinstance(j, bool) and 1 <= j <= len(cands) else None
        # Its title said back: a number that slipped to the next row holds back nothing.
        got[a["news"]] = row if row and words(a.get("title")) == words(row["title"]) else None
    return got


def same_story_both(first, second, asks, items=None, record=None):
    """Two helpers' lines, each read by same_story and settled by Two-checks' `both`: {question number: the row the first
    names when both call the News a repeat, or None when either says null}. A question either gave no line for is left
    out (a check down): its News goes up. One helper held St. Cloud LIVE's "Buslee finds fit at CSB" back as "BBBS
    receives $825,000 gift" on 2026-12-24 (BP app area-news 07). Not the same row: a place that has told a story twice
    has two right rows, and two helpers naming one each is still that story (check_repeats.py: Flour & Flower's
    Thanksgiving orders). `items` names each question in `record`'s split rows."""
    readings, out = [same_story(first, asks), same_story(second, asks)], {}
    for i in range(1, len(asks) + 1):
        # "" is a check down (no line), True a row named, False a null
        said = ["" if i not in got else got[i] is not None for got in readings]
        held = two_checks.agree("Does this News repeat a row under it?", items[i - 1] if items else str(i),
                                two_checks.told(*said), settle="both", agent="repeat check", record=record)
        if held is not None:
            out[i] = readings[0][i] if held else None
    return out


def repeat_key(n):
    return f"{n['source_name']}\n{n['title'].lower()}"


def page_key(n):
    """A News by its host and the post the judge read it on (`page`, judge.md), or None: the same whatever the title. On Nov 23 the
    judge shortened three titles after their questions were laid out, and their answers were lost (BP app watch-every-place 52)."""
    return n.get("page") and f"{n['source_name'].strip()}\npage:{n['page']}"


def answer_key(n, asked):
    """The key of a News's answer in `asked`: its title's, else its page's, kept only for a page with one News (questions)."""
    return next((k for k in (repeat_key(n), page_key(n)) if k in asked), None)


# A new Event the word rules leave on its own, beside another that day it may be (BP app watch-every-place 42): a model
# says (sources/models/repeat.md, "Events"). No rule can: of 41 such pairs live on 2026-11-22 only 3 were one event, and
# one host's two at one start were the Church of Saint Joseph's Mass and its Children's Liturgy. EVENT_ASK_MOST a question.
EVENT_ASK_MOST = 5


def one_slip(x, y):
    """One long word typed two ways: a letter changed, added or left out ("stationary", "stationery")."""
    if min(len(x), len(y)) < 6 or not (x + y).isalpha():
        return False
    i = next((i for i, (p, q) in enumerate(zip(x, y)) if p != q), min(len(x), len(y)))
    return x[i + 1:] == y[i + 1:] or x[i:] == y[i + 1:] or x[i + 1:] == y[i:]


def worth_a_look(a, b):
    """Two Events' facts that may be one event, for the model: the same day and start (or no time on one), the same team
    words, the new one no game (a post about a listed game is asked, and its yes makes it a Mention; a calendar game is
    never folded into a post: watch-every-place 56), and titles alike (one's words inside the other's, or two thirds of the shorter's, read
    whole and with each other's host's name out, a long word one letter off read as the same); one title the other's host ("Great River Chorale" on the WinterWalk's
    page is the chorale's own concert); one host's two at one start; or a word in common where they can be one place (the
    same registry place, none on one, or hosts sharing a name: CSB + SJU Music and CSB SJU Campus Events). The morning
    report's "Possible doubles", watch-every-place 42's take-outs."""
    if a["day"] != b["day"] or b["game"] or a["title"] & TEAM != b["title"] & TEAM:
        return False
    if not (a["at"] == b["at"] or a["at"] is None or b["at"] is None):
        return False
    plain = lambda t: t - FILLER - {"annual", "event", "live"}
    alike = lambda x, y: bool(x & y) and (x <= y or y <= x or len(x & y) >= 2 and len(x & y) >= 2 / 3 * min(len(x), len(y)))
    mine, theirs = plain(a["title"]), plain(b["title"])
    # Bruno Press's story said "Stationary Saturday", its post "Stationery Saturday" (watch-every-place 72)
    theirs = {next((m for m in sorted(mine) if one_slip(m, w)), w) for w in theirs}
    if alike(mine, theirs) or alike(mine - b["names"], theirs - a["names"]):
        return True
    if a["title"] == b["names"] or b["title"] == a["names"] or a["poster"] == b["poster"] and a["at"] and a["at"] == b["at"]:
        return True
    one_place = bool(a["entry"]) and a["entry"] == b["entry"] or not (a["place"] and b["place"]) \
        or bool(plain(a["names"]) & plain(b["names"]))
    return bool(mine & theirs) and one_place


def event_key(row):
    """A new Event's question and answer, the same in the titles step and in save: its source and id."""
    return f"{row['source_name']}\n{row['source_uid']}"


def look_key(g):
    """What a question's numbered row stands for: a listed Event's id, or this read's first copy of one."""
    return g["old"]["id"] if g["old"] else event_key(g["items"][0][1]["row"])


def _when(row):
    day = date.fromisoformat(str(row["event_date"])[:10])
    t = None if row.get("all_day") else parse_clock(row.get("start_time"))
    return f"{day:%a %b} {day.day}" + (f", {clock(datetime.combine(day, t))}" if t else ", no time")


def event_line(row, about=None):
    place = row.get("location") or "no place"
    words_ = _short(about if about is not None else row.get("description"), 200)
    return f"{row['title']}, listed by {row['source_name']}: {_when(row)}, at {place}." + (f" {words_}" if words_ else "")


def event_questions(asks, today, abouts=None, start=1):
    """The model's message for new Events (repeat.md, "Events"): each numbered from `start`, over the Events that day
    it may be (worth_a_look). `abouts`: {listed Event id: its About}, which the writer's list leaves out."""
    abouts = abouts or {}
    out = [f"Today is {today:%A, %b} {today.day}, {today.year}.\n"]
    for i, (row, cands) in enumerate(asks, start):
        out.append(f"## Event {i}: {event_line(row)}")
        # Its host's News (news_told) as told() lays one out: "News written Dec 16: ...".
        out += [f"  {j}. {event_line(c, abouts.get(c.get('id'))) if c.get('event_date') else story_line(c, today)}"
                for j, c in enumerate(cands, 1)]
        out.append("")
    return "\n".join(out)


def same_event_answers(answer, asks, keeps=None):
    """The model's `event` lines as {question number: the index of the row it is, from 0, or None}. A number it made up,
    or a title said back wrong, is None: a slip never joins two events. `keeps`, a dict, gets each line's `keep`: which
    of an Event and its host's News stays (repeat.md, "An Event that is a News already there")."""
    got = {}
    for line in (answer or "").splitlines():
        line = line.strip().strip(",")
        try:
            a = json.loads(line) if line.startswith("{") else None
        except ValueError:
            continue
        if not isinstance(a, dict) or not isinstance(a.get("event"), int) or not 1 <= a["event"] <= len(asks):
            continue
        cands, j = asks[a["event"] - 1][1], a.get("same_as")
        ok = isinstance(j, int) and not isinstance(j, bool) and 1 <= j <= len(cands)
        got[a["event"]] = j - 1 if ok and words(a.get("title")) == words(cands[j - 1]["title"]) else None
        if keeps is not None:
            keeps[a["event"]] = a.get("keep")
    return got


def questions(result, items, today, abouts=None):
    """plan's questions (`ask`, `ask_events`) as the helpers' messages, the News's batches first and the Events' after,
    each kind numbered from 1 through its batches so the helpers' lines share one file, and what each number stands
    for, (News, Events), to save and give back to news_answers and event_answers. A News stands under its title's key
    and, where its page gave one News of `items`, its page's: a title shortened after this keeps its answer."""
    asks, event_asks, size = result["ask"], result["ask_events"], REPEAT_BATCH
    batches = [repeat_questions(asks[b:b + size], today, b + 1) for b in range(0, len(asks), size)]
    batches += [event_questions(event_asks[b:b + size], today, abouts, b + 1) for b in range(0, len(event_asks), size)]
    per_page = Counter(page_key(it) for it in items if isinstance(it, dict) and it.get("kind") == "news"
                       and isinstance(it.get("source_name"), str))
    news = [[[repeat_key(n)] + [k for k in [page_key(n)] if k and per_page[k] == 1], c] for n, c in asks]
    events = [[event_key(row), [[c.get("id") or event_key(c) if c.get("event_date") else f"news:{c['id']}", c["title"]]
                                for c in cands]] for row, cands in event_asks]
    return batches, (news, events)


def news_answers(asked, first, second, record=None):
    """{each key of a News in `asked` (questions): the first helper's row when both call it a repeat, or None} from the two helpers'
    lines (same_story_both), and how many both answered: plan's `asked`."""
    got = same_story_both(first, second, [({}, cands) for _, cands in asked], [keys[0] for keys, _ in asked], record)
    return {key: got[i] for i, (keys, _) in enumerate(asked, 1) if i in got for key in keys}, len(got)


def event_answers(asked, answer):
    """{a new Event's key in `asked` (questions): the key of the Event it is, or None} from the helpers' `event` lines:
    plan's `asked_events`. Its host's News it tells again is {"news": its id, "keep": "event" or "news"}: the News stays
    unless the model says the Event says more (backlog 79)."""
    keeps = {}
    got = same_event_answers(answer, [({}, [{"title": t} for _, t in cands]) for _, cands in asked], keeps)
    out = {}
    for i, (key, cands) in enumerate(asked, 1):
        if i in got:
            said = cands[got[i]][0] if got[i] is not None else None
            if said and said.startswith("news:"):
                said = {"news": said[5:], "keep": "event" if keeps.get(i) == "event" else "news"}
            out[key] = said
    return out


def group(old=None, facts=None, home=HOME):
    return {"id": old and old["id"], "old": old, "facts": facts or listed_facts(old, home), "items": [],
            "row": None, "mentions": [dict(m) for m in (old or {}).get("mentions") or []]}


def plan(items, existing, today, interests, town=TOWNS[DEFAULT], titles=None, teams=None, recent_news=(),
         history=None, asked=None, asked_events=None):
    """Judged items + the events already listed -> what to write, and each item's outcome.
    `recent_news`: this week's News already in the app (news_in_db), so a repeat isn't added.
    `history`: the News (any status) and Events its News's places have from the last two weeks (history_in_db). The
    title rule reads its News too, so a take-out stands; a News it leaves gets a question in
    out["ask"], [(News, what its place has)], for a model (sources/models/repeat.md), unless `asked` answers it: {repeat_key(News as read): the row it repeats,
    or None} (BP app smooth-mornings 16). With no history, only a News event_told() matches to this read's Events is asked.
    A new Event the word rules leave on its own beside one that day it may be (worth_a_look) gets a question in
    out["ask_events"], [(its row, [the rows it may be])], unless `asked_events` answers it: {event_key: the look_key of the
    one it is, or None}; the model's yes makes it that one's Mention (BP app watch-every-place 42). Its question also
    names its host's live News it may tell again (news_told); an answer {"news": id, "keep": ...} leaves the Event out
    (keep "news") or puts it up and the News in out["hide_news"], [(News, Event row)], for hide_news (BP app backlog 79).
    `titles`: this morning's shorter titles for long ones, {tidied title: short} (long_titles, long_headlines).
    `teams`: known_teams(); without it a game's names become ids, which apply() refuses."""
    home = town["label"]
    out = {"events": [], "news": [], "outcomes": [None] * len(items), "notes": [], "cancelled": [], "restored": [],
           "checks": [], "teams_checked": teams is not None, "ask": [], "ask_events": [], "closed": [], "opened": [],
           "hide_news": [], "hosts": [], "held": {},
           # writer_wins needs each listed Event's About and stamps: a listed_for_writer from before it has none.
           "listed_whole": all("about_written_at" in r and "judge_was" in r for r in existing)}
    asked, asked_events, said_same = asked or {}, asked_events or {}, set()
    taken_out = [r for r in history or () if not r.get("event_date") and r.get("status") != "published" and still_told(r, today)]
    # Gone from the Town feed but inside REPEAT_DAYS: American Legion Post 328's "Legion needs gift bags" came 7 days
    # and 57 seconds after "Gift Bag Donations for the VA" (2026-12-13, BP app backlog 56).
    shown_before = [r for r in history or () if not r.get("event_date") and r.get("status") == "published" and still_told(r, today)]
    events = [r for r in history or () if r.get("event_date")] + events_read(items, town)
    made = {}  # this run's new teams, by id: their one name
    teams = copy.copy(teams)  # a new team joins this run's names alone: a save plans twice (morning.write)
    schedules, catalogs, called_off = [], [], set()
    read_uids = {str(j.get("source_uid")) for it in items if isinstance(it, dict)
                 for j in (it, *it.get("joined", ())) if j.get("source_uid")}
    # A host's Facebook event this read gives one start (the same event read twice is still one): known by its number.
    # One page with a matinee and an evening show, or several dates, keeps an id per start.
    starts = {}
    for it in items:
        if isinstance(it, dict) and it.get("kind") == "event" and facebook_event(it.get("source_url")):
            starts.setdefault((str(it.get("source_name") or "").strip(), facebook_event(it["source_url"])),
                              set()).add(str(it.get("start") or ""))
    groups, by_uid, news, also, games = [group(row, home=home) for row in existing], {}, {}, {}, {}
    for g in groups:
        for m in [g["old"]] + g["mentions"]:
            if m.get("source_uid"):
                by_uid[(m["source_name"], m["source_uid"])] = g
                if str(m["source_uid"]).startswith("bound:"):
                    games.setdefault(m["source_uid"], []).append(g)
    # One event a reader read under two ids (read_events.one_each): the copy already listed stands, so its card stays
    # and no second one is made (BP app data-audit 05, Conference Kick).
    items = [next((j for j in it["joined"] if listed_as(by_uid, games, j.get("source_name"), j.get("source_uid"))), it)
             if isinstance(it, dict) and it.get("joined")
             and not listed_as(by_uid, games, it.get("source_name"), it.get("source_uid"))
             else it for it in items]
    items = [{k: v for k, v in it.items() if k != "joined"} if isinstance(it, dict) and "joined" in it else it for it in items]
    # One story from several outlets is one News, the free outlet's first (BP app area-news 02): an outlet's News that
    # may ask for a subscription is planned after the rest, so it is the repeat. Each outcome keeps its item's number.
    behind = lambda it: isinstance(it, dict) and it.get("kind") == "news" and paywalled(it.get("source_name"))
    for i, it in sorted(enumerate(items), key=lambda x: behind(x[1])):
        if isinstance(it, dict) and it.get("kind") == "schedule":
            schedules.append(it)
            out["outcomes"][i] = ("schedule", f"{len(it.get('sources') or [])} schedules read whole, "
                                              f"{it.get('from')} to {it.get('through')}")
            continue
        if isinstance(it, dict) and it.get("kind") == "catalog":
            catalogs.append(it)
            out["outcomes"][i] = ("catalog", f"{len(it.get('uids') or [])} programs on its list")
            continue
        if isinstance(it, dict) and it.get("kind") == "cancelled":
            number = facebook_event(it.get("source_url"))
            if number:
                called_off.add((str(it.get("source_name") or "").strip(), number))
            out["outcomes"][i] = ("cancelled", f"by its host: {it.get('source_url')}" if number else "no Facebook event link")
            continue
        why = skip_reason(it, town)
        if not why and it["kind"] == "news":
            n, why = news_of(it, interests, out["notes"], today, titles)
        elif not why:
            ev, why = event_of(it, today, interests, home, out["notes"], titles, teams, made)
        if why:
            out["outcomes"][i] = ("skipped", why)
        elif it["kind"] == "news":
            # The title as read too, when the morning gave it a short one: News written before it was short.
            read = tidy_title(it["title"], it["source_name"], event=False)
            seen = [*recent_news, *taken_out, *shown_before, *news.values()]
            old = repeat_of(n, seen, today) or read != n["title"] and repeat_of({**n, "title": read}, seen, today)
            if old:
                out["outcomes"][i] = ("repeat", f"of {old['title']!r} ({'taken out' if old in taken_out else 'already in the app'})")
                continue
            # One post is one News (smooth-mornings 05): a second News from the same post joins the first's
            # blurb by its title (Well & Company's one post was three News on Oct 23).
            post = own_link(n["source_url"]) and next((m for m in news.values() if m["source_name"] == n["source_name"]
                                                       and same_link(m["source_url"], n["source_url"])), None)
            if post:
                also.setdefault(id(post), (post, []))[1].append(n["title"])
                out["outcomes"][i] = ("folded", f"{n['title']!r} into {post['title']!r}, the News of the post they share")
                continue
            # The word rules leave it: a model reads it beside what its place has (smooth-mornings 16).
            # An Event from its place on its days telling the same thing (event_told) goes first in the question.
            mine = {**n, "title": read, "page": it.get("page")}
            if (key := answer_key(mine, asked)) is not None:
                if same := asked[key]:
                    out["outcomes"][i] = ("repeat", f"{read!r}, the same story as {same['title']!r} (the model says)")
                    out["held"][i] = (mine, same)  # the question, for the report (area-news 07)
                    continue
            else:
                candidates = told(mine, [*history, *news.values()], today) if history is not None else []
                if ev := event_told(n, events, today):
                    candidates = [ev, *(c for c in candidates if c is not ev)][:REPEAT_MOST]
                if candidates:
                    out["ask"].append((mine, candidates))
            # Area news waits, unseen, for its level (importance.py publishes a 4 or 5; BP app area-news 02).
            spot = outlet_place(it, town) if outlet(it["source_name"]) else HOME_NEWS
            if spot != HOME_NEWS:
                n["town"] = spot
            # A game story on a team with a page goes up at once, with its teams: the Town feed shows it to their
            # followers at any level, to everyone at 4 or 5 or after a Big game (BP app area-news 05).
            ours = story_teams(it, teams) if outlet(it["source_name"]) else []
            if ours or spot != HOME_NEWS and it.get("teams"):
                n["team_ids"] = ours  # empty: a game story with no team of ours, so importance.py keeps it off Community
            politics = outlet(it["source_name"]) and it.get("politics") is True
            n["status"] = "community" if politics else "published" if spot == HOME_NEWS or ours else "staging"
            news[(n["title"].lower(), n["source_name"], n["starts_at"])] = n
            out["outcomes"][i] = ("news", "local politics: on Community only" if politics
                                  else f"game story: {', '.join(ours)}'s followers" if ours
                                  else "" if spot == HOME_NEWS else f"Area news ({spot}): in the Town feed at level 4 or 5, else on Community")
        else:
            number = facebook_event(ev["row"]["source_url"])
            one_start = number and len(starts.get((ev["row"]["source_name"], number), ())) == 1
            if one_start and not it.get("source_uid"):
                ev["row"]["source_uid"] = f"fb:{number}"
            key = (ev["row"]["source_name"], ev["row"]["source_uid"])
            # A shown, timed listing first: a no-time mention joins it, not a hidden copy.
            # A show open for days (read_events.show_runs) is known by its run id alone: its Event started
            # weeks ago, outside the listed days, and a day's old copy must not take it (town-feed 62).
            run = key[1].startswith("run:")
            g = listed_as(by_uid, games, *key) or same_sitting(groups, *key, ev["row"]["source_url"]) or (None if run else min((g for g in groups if (joins(g, ev["facts"])
                                                              or one_start and one_facebook_event(g, ev["row"], ev["facts"])
                                                              or same_show(g["facts"], ev["facts"]))
                                        and not own_ids_differ(g, *key, ev["facts"])),
                                       key=lambda g: ((g["old"] or {}).get("status") == "rejected",
                                                      g["facts"]["at"] is None), default=None))
            # A copy taken out, read again while the Event it copied shows: that one's Mention, and the copy stays out. Its
            # post in new words sent Apollo's "Apollo vs Spring Lake Park" back to Review (watch-every-place 72).
            twin = g and g["old"] and g["old"]["status"] == "rejected" and next(
                (o for o in groups if o is not g and o["old"] and o["old"]["status"] == "approved" and not o["old"].get("cancelled_at")
                 and joins(o, ev["facts"]) and not own_ids_differ(o, *key, ev["facts"])), None)
            nights = [] if run else its_nights(ev["facts"], groups)  # the run read again after its nights: a Mention of the first
            g = nights[0] if nights else twin or g
            if g is None and not run:
                # What the word rules leave: a model says whether it is one of the Events that day it may be (a
                # co-host's Facebook event, a department's page, a band's own listing; watch-every-place 42). Never
                # one taken out: a wrong yes there would hide a real event.
                look = sorted((o for o in groups if worth_a_look(o["facts"], ev["facts"])
                               and (o["old"] or {}).get("status") != "rejected" and (o["old"] or o["items"])
                               and not own_ids_differ(o, *key, ev["facts"])),
                              key=lambda o: -len(o["facts"]["title"] & ev["facts"]["title"]))[:EVENT_ASK_MOST]
                # Its host's live News telling the same sale or sign-up (backlog 79): the model keeps the one that says
                # more, the News (its prices) or the Event (its day and place), and the other comes out.
                heard = [] if ev["facts"]["game"] else news_told(ev["row"], history or (), today)
                said = asked_events.get(event_key(ev["row"]))
                if isinstance(said, dict):
                    n = next((x for x in heard if x["id"] == said["news"]), None)
                    if n and said["keep"] == "news":
                        out["outcomes"][i] = ("repeat", f"of the News {n['title']!r}, which says more (the model says)")
                        continue
                    if n:
                        out["hide_news"].append((n, ev["row"]))
                elif event_key(ev["row"]) in asked_events:
                    g = next((o for o in look if look_key(o) == said), None)
                    if g:
                        said_same.add(i)
                elif look or heard:
                    out["ask_events"].append((ev["row"], [*(o["old"] or o["items"][0][1]["row"] for o in look), *heard]))
            if g is None:
                # Two of one source's own ids are two events; nothing for Jesse to settle.
                near = [g for g in groups if maybe_one(g, ev["facts"]) and not own_ids_differ(g, *key, ev["facts"]) and not run]
                for o in near:
                    other = o["old"]["title"] if o["old"] else o["items"][0][1]["row"]["title"]
                    out["notes"].append(f"kept apart: {ev['row']['title']!r} and {other!r} on "
                                        f"{ev['row']['event_date']}; if they are one event, Jesse settles it")
                g = group(facts=ev["facts"])
                groups.append(g)
            by_uid[key] = g
            # A listed show read under another id (its page dates it the day it is read): a Mention only, so the Event
            # keeps its first day, its words and its status, and a copy taken out stays out (loopholes 21).
            ev["show"] = bool(twin or nights) or g["old"] is not None and g["old"].get("source_uid") != key[1] and same_show(g["facts"], ev["facts"])
            g["items"].append((i, ev))
            m = mention(it, key[1])
            g["mentions"] = [x for x in g["mentions"]
                             if (x["source_name"], x.get("source_url")) != (m["source_name"], m["source_url"])] + [m]
    for post, titles in also.values():
        post["blurb"] = " ".join(x for x in (post["blurb"], f"Also: {'; '.join(titles)}.") if x)
    out["news"] = list(news.values())

    for g in groups:
        if not g["items"]:
            continue
        old = g["old"]
        if old:
            # The listed row's own source re-reading it: by the same uid, by the second id it posted the
            # row under (posted_twice; the campus calendar lists only the new one), or (no ids on that
            # source) the same event a little reworded or retimed. It keeps its uid.
            # A read that gives no time says nothing of a timed Event's time or end: a Mention only (Jesse, 2026-11-06).
            # A listing with its own id speaks for itself when it drops its time, and a run over days changes the Event.
            # The row's own id from another source is the same listing too (an id is one row: club_events_source_uid_key):
            # Bound lists a meet under one id on every school in it, and read_events.one_each keeps the venue school's
            # copy, so a meet moved to Tech's pool came only from Tech and Apollo's row kept its old pool, time and no
            # teams (BP app game-card 19).
            mine = [(i, ev) for i, ev in g["items"] if not ev["show"] and (ev["row"]["source_name"] == lister(old)
                                                         or real_uid(old.get("source_uid"))
                                                         and ev["row"]["source_uid"] == old["source_uid"])
                    and not (g["facts"]["at"] and ev["facts"]["at"] is None and not ev["row"]["end_at"]
                             and not real_uid(ev["row"]["source_uid"]))]
            uid = old.get("source_uid")
            # A copy joined only as one meet (one_meet) is a Mention: Apollo's "Apollo Meet" at 8:30 AM never retitles
            # or retimes its "Knowledge Bowl Meet" at 9 AM, and one with no time never takes the listed one's.
            primary = next(((i, ev) for i, ev in mine if ev["row"]["source_uid"] == uid),
                           next(((i, ev) for i, ev in mine if real_uid(ev["row"]["source_uid"]) == real_uid(uid)
                                 and uid and not (one_meet(g["facts"], ev["facts"])
                                                  and (g["facts"]["at"] and ev["facts"]["at"] is None
                                                       or not same_event(g["facts"], ev["facts"])))
                                 and not bare_game(g["facts"], ev["facts"])), None))
            filled = False
            if primary is None and g["facts"]["at"] is None:
                # Another source gives the time this one left out: the listed event takes it, under
                # its own source and title (Jesse, 2026-10-27: "always be looking for updates").
                primary = next(((i, ev) for i, ev in g["items"] if ev["facts"]["at"] and not ev["show"]), None)
                filled = primary is not None
            g["status"] = old["status"]  # one waiting for its check still waits (event_check.py)
        else:
            # The copy kept (smooth-mornings 08): a game (a post about it is its Mention: watch-every-place 56), official,
            # then the place's own host's, then a timed one, then one with a place; the rest are its Mentions, and a
            # timed one gives it its time.
            primary = min(g["items"], key=lambda e: (not e[1]["facts"]["game"], items[e[0]]["trust"] != "official",
                                                     not own_host(e[1]["facts"]),
                                                     e[1]["facts"]["at"] is None, not e[1]["facts"]["place"]))
            # Only a time from the kept copy's own day: Nov 1's all-day copy never reads "Nov 1, 4 PM".
            timed = next((ev for _, ev in g["items"]
                          if ev["facts"]["at"] and ev["facts"]["day"] == primary[1]["facts"]["day"]), None)
            g["status"] = "pending"  # until its check (event_check.py)
        if old and primary and not filled and old["status"] != "rejected" and back_home(g["facts"], old, primary[1]):
            # Not a move: the calendar's own place, which every listing on it has.
            out["notes"].append(f"kept at {old['location']!r}: {old['title']!r} on {str(old['event_date'])[:10]} now reads as "
                                f"at {old['source_name']}'s own place")
            primary[1]["row"].update(location=old["location"], place_entry_id=g["facts"]["entry"])
        elif old and primary and old["status"] != "rejected" and unsaid_move(old, g["facts"]["entry"], primary[1],
                                                                              items[primary[0]].get("words")):
            # Not a move its source said: the old place stays, the read is its Mention, and the source judge looks
            # (main_source.settle, then the feed judge, then Jesse).
            to, by = primary[1]["row"]["location"], primary[1]["row"]["source_name"]
            out["checks"].append((old["id"], f"{old['title']} ({str(old['event_date'])[:10]}): {by} now puts it at {to}, "
                                             f"a place its own words don't name; it stays at {old['location']}.", to))
            primary[1]["row"].update(location=old["location"], place_entry_id=g["facts"]["entry"])
        if primary:
            row = dict(primary[1]["row"], status="pending")
            # Everyone's when any mention this morning is (a school's own page and Bound's followers-only copy).
            row["followers_only"] = all(ev["row"]["followers_only"] for _, ev in g["items"])
            # A meet's schools from every mention (town-feed 95); writer_wins keeps the listed ones too.
            row["meet_teams"] = sorted({t for _, ev in g["items"] for t in ev["row"].get("meet_teams") or []}) or None
            # Its activity from whichever mention names one (Bound's), so a public page's row still lands on it; the school's
            # own name for it before the league's ("Competitive Dance", not "Dance Team": town-feed 95).
            named = next((ev["row"] for _, ev in sorted(g["items"], key=lambda x: x[1]["facts"].get("league_meet", False))
                          if ev["row"]["activity_team"]), row)
            if old and old.get("activity_name") and str(named.get("source_uid") or "").startswith("mshsl:meet:"):
                named = old  # a morning that read only the league's copy keeps the listed name too
            row["activity_team"], row["activity_name"] = named["activity_team"], named["activity_name"]
            host, made_with = who_hosts(g, primary)
            row["collab_entry_ids"] = list(dict.fromkeys([*row["collab_entry_ids"], *made_with]))[:2]
            # The host's own calendar knows when it ends: Kennedy's says 8 PM, Apollo's keeps its auditorium until 9.
            # A morning that read only Apollo's keeps the end Kennedy's gave, while the start stands.
            if host != primary[1]["row"]["source_name"]:
                when = lambda f: (f["day"], f["at"])
                theirs = [ev for _, ev in g["items"] if ev["row"]["source_name"] == host]
                ends = [ev["row"]["end_at"] for ev in theirs if when(ev["facts"]) == when(primary[1]["facts"])]
                if old and not theirs and any(m["source_name"] == host for m in g["mentions"]) and when(g["facts"]) == when(primary[1]["facts"]):
                    ends = [old.get("end_at")]
                row["end_at"] = next(filter(None, ends), row["end_at"])
            if old:
                # The listed row, by its own key: another school's copy under the same Bound id once made a second row.
                row["source_name"], row["source_uid"] = old["source_name"], old["source_uid"]
                if filled:
                    row["title"] = old["title"]
                    # A post that gives a listed game its time leaves it a game (watch-every-place 56).
                    row.update({k: old[k] for k in ("sport", "team_ids", "team_names", "team_shorts", "occasion") if old.get(k)})
                # Which writer wins on each fact: writer_wins.TABLE (codebase-health-3 04). apply_judged writes the change.
                if (is_game(row) and old["status"] == "rejected" and old.get("review_reason") != "wrong_title"
                        and set(row.get("team_ids") or []) == set(old.get("team_ids") or [])):
                    row["title"] = old["title"]  # a game taken out: the same teams in new words aren't another look (event-of-the-day 04)
                decided = writer_wins.decide(old, "source", dict(row, status=g["status"], game=is_game(row)))
                row.update(decided)
                if (old["status"] == "rejected" and old.get("review_reason") not in (None, "not_event")
                        and any(row.get(k) != old.get(k) for k in ("title", "event_date", "start_time", "all_day", "location"))):
                    g["status"] = row["status"] = decided["status"] = "pending"  # a misread its source changed gets another look
                g["change"] = writer_wins.changed(old, decided)
            if not old and host != row["source_name"]:
                out["notes"].append(f"host: {row['title']!r} on {row['event_date']} is {host}'s, listed by {row['source_name']}")
                row["source_name"] = host
            if not old and timed and row["all_day"] and not row["end_at"]:
                row.update({k: timed["row"][k] for k in ("start_time", "all_day", "end_at")})
            g["row"] = row
            # Sign-ups: any of its own source's items this read (another source that only gave it a time says nothing). Only
            # the Event's own id says it is open again: the judge writes `closed` only when it is, so no word is no answer.
            was, said = (old or {}).get("signups_closed_by"), [primary[1]] if not old else [ev for _, ev in mine]
            shut = next((ev for ev in said if ev["closed"]), None)
            if g["status"] == "rejected":
                pass
            elif shut and not was:
                out["closed"].append((row, "catalog" if str(shut["row"]["source_uid"]).startswith("rec1:") else "listing"))
            elif not shut and was in ("listing", "catalog") and any(
                    ev["closed"] is False and ev["row"]["source_uid"] == old.get("source_uid") for ev in said):
                out["opened"].append(row)
        elif old:
            # A meet's schools from a Mention too (town-feed 95): the league lists the Quad under Eden Valley-Watkins, and
            # the row kept is Apollo's own calendar's. Only that column, and the status a mention publishes.
            schools = sorted({*(old.get("meet_teams") or []), *(t for _, ev in g["items"] for t in ev["row"].get("meet_teams") or [])})
            if schools != sorted(old.get("meet_teams") or []):
                g["row"] = {"source_name": old["source_name"], "source_uid": old["source_uid"]}
                g["change"] = {"meet_teams": schools, **({"status": g["status"]} if g["status"] != old["status"] else {})}
        if old and (theirs := host_listing(g)):
            out["hosts"].append((old, theirs))
        elif old and primary and host != old["source_name"] and (old["status"] == "approved" or waits(old)) \
                and old.get("found", True) and not old.get("cancelled_at"):
            # The name alone: its id, link, title and place stay its listing's.
            out["hosts"].append((old, {"source_name": host}))
        for i, ev in g["items"]:
            if old:
                detail = f"into {old['title']!r} {str(old['event_date'])[:10]} (already listed" + \
                         (", same source)" if (i, ev) == primary else ")")
                if g["status"] != old["status"]:
                    detail += "; this mention publishes it"
                elif g["status"] != "approved":
                    detail += f"; stays {g['status']}"
                out["outcomes"][i] = ("merged", detail)
            elif (i, ev) == primary:
                out["outcomes"][i] = ("published", "")
            else:
                out["outcomes"][i] = ("merged", f"with #{primary[0] + 1} {primary[1]['row']['title']!r}")
        if said_same & {i for i, _ in g["items"]}:  # the copy left out is the one the report names
            for i, _ in g["items"]:
                if out["outcomes"][i][0] == "merged":
                    out["outcomes"][i] = ("merged", out["outcomes"][i][1] + " (the model says)")
        out["events"].append(g)

    for g in groups:
        old = g["old"]
        if not old or not old.get("found", True):
            continue
        uid = str(old.get("source_uid") or "")
        if not old.get("signups_closed_by") and g["row"] not in [r for r, _ in out["closed"]] and old.get("status") == "approved" \
                and str(old["event_date"])[:10] >= today.isoformat() and any(
                    c.get("uids") and uid.startswith(c.get("uid_prefix") or "\0") and uid not in c["uids"]
                    and lister(old) == c.get("source_name") for c in catalogs):
            out["closed"].append((old, "catalog"))
        if g["items"]:
            if old.get("cancelled_at"):
                out["restored"].append(old)
            continue
        day, uid = str(old["event_date"])[:10], str(old.get("source_uid") or "")
        # A shared Bound id is read under one school a morning (read_events.one_each): another school's copy of it is
        # still listed, not called off (BP app data-audit 05, the Dec 4 Defender meets).
        if not old.get("cancelled_at") and old.get("status") != "rejected" and (any(
                uid.startswith(s.get("uid_prefix") or "\0") and lister(old) in (s.get("sources") or ())
                and uid not in read_uids
                and str(s.get("from")) <= day <= str(s.get("through")) for s in schedules)
                or any((m["source_name"], facebook_event(m.get("source_url"))) in called_off
                       for m in g["mentions"] if m["source_name"] == lister(old))):
            out["cancelled"].append(old)
    return out


def payloads(result):
    """This morning's writes, as public.apply_judged takes them: a new Event whole, a listed one as its key and the
    columns that change (writer_wins), which the database writes as given; one with nothing to change isn't sent."""
    # Each marked as this plan's (writer_wins.PLAN): apply_judged refuses an Event from a plan before it.
    events = [{"plan": writer_wins.PLAN, **g["row"]} if not g["old"] else
              {"plan": writer_wins.PLAN, "source_name": g["row"]["source_name"], "source_uid": g["row"]["source_uid"], **g["change"],
               # The teams' names, for a game read with new teams (apply_judged makes their rows).
               **({k: g["row"][k] for k in ("team_names", "team_shorts")} if "team_ids" in g["change"] else {})}
              for g in result["events"] if g["row"] and (not g["old"] or g.get("change"))]
    mentions = [dict({k: v for k, v in m.items() if k != "new"},
                     **({"event_id": g["id"]} if g["id"] else
                        {"event_source_name": g["row"]["source_name"], "event_source_uid": g["row"]["source_uid"]}))
                for g in result["events"] for m in g["mentions"] if m.get("new")]
    upgrades = [g["id"] for g in result["events"]
                if g["old"] and not g["row"] and g["status"] != g["old"]["status"]]
    return json.loads(json.dumps({"p_events": events, "p_mentions": mentions, "p_upgrades": upgrades,
                                  "p_news": result["news"],
                                  "p_cancelled": [o["id"] for o in result.get("cancelled", [])],
                                  "p_restored": [o["id"] for o in result.get("restored", [])]},
                                 ensure_ascii=False, default=str))


KEYS = ("p_events", "p_mentions", "p_upgrades", "p_news", "p_cancelled", "p_restored")


def to_sql(result, today):
    """The same writes as one call to run by hand, every payload dollar-quoted."""
    p = payloads(result)
    texts = [json.dumps(p[k], ensure_ascii=False) for k in KEYS]
    tag = "j" + secrets.token_hex(8)
    assert not any(f"${tag}$" in t for t in texts)
    args = ",\n  ".join(f"${tag}${t}${tag}$::jsonb" for t in texts)
    return (f"-- write_judged.py, {today}: {len(p['p_events'])} events, {len(p['p_mentions'])} mentions, "
            f"{len(p['p_upgrades'])} published by a new mention, {len(p['p_news'])} news, "
            f"{len(p['p_cancelled'])} cancelled, {len(p['p_restored'])} back on.\n"
            "-- Run only after Jesse's yes. The plan decided every value (writer_wins); public.apply_judged writes them.\n"
            f"select public.apply_judged(\n  {args});\n")


def apply(result, db=None):
    """The live write, over the service role key: one call, all or nothing."""
    if not result.get("teams_checked"):
        sys.exit("[judged] refused: the plan didn't look its games' teams up (plan(..., teams=known_teams()))")
    if not result.get("listed_whole", True):
        sys.exit("[judged] refused: listed_for_writer gave no About or stamps (from before codebase-health-3 04's migration)")
    return (db or Supabase()).rest("POST", "rpc/apply_judged", payloads(result))


def mark_signups(result, db=None, dry_run=False):
    """Marks each Event whose sign-ups the plan found closed or open again (after apply, so a new one has its row), and
    says so in the report's lines. A mark the database refuses is a line: the items are saved, and the next read tries again."""
    lines = []
    for row, by, word in [(r, by, "Sign-ups closed, out of the Town feed") for r, by in result["closed"]] + \
            [(r, None, "Sign-ups open again, back in the Town feed") for r in result["opened"]]:
        said = f"- {word}: {str(row['event_date'])[:10]} {row['title']} ({row['source_name']})"
        if not dry_run:
            try:
                (db or Supabase()).rest("PATCH", f"club_events?source_name=eq.{quote(row['source_name'])}&source_uid=eq.{quote(str(row['source_uid']))}"
                                        f"&signups_closed_by={'is.null' if by else 'in.(listing,catalog)'}",
                                        {"signups_closed_by": by}, prefer="return=minimal")
            except DbError as e:
                said = f"[morning] sign-ups mark failed for {row['title']}: {' '.join(str(e).split())[:200]}"
        lines.append(said)
    return lines


def hide_news(result, db=None, dry_run=False):
    """Takes out each News the model said its new Event tells better (plan's hide_news; BP app backlog 79), after apply,
    so the Event is up first, and says so in the report's lines. Only a News still published: a take-out by hand stands."""
    lines = []
    for n, row in result.get("hide_news", []):
        said = f"- Taken out, its Event says more: News {n['title']!r} ({n['source_name']}), now the Event {row['title']!r} on {row['event_date']}"
        if not dry_run:
            try:
                (db or Supabase()).rest("PATCH", f"board_items?id=eq.{n['id']}&status=eq.published", {"status": "archived"},
                                        prefer="return=minimal")
            except DbError as e:
                said = f"[morning] News take-out failed for {n['title']}: {' '.join(str(e).split())[:200]}"
        lines.append(said)
    return lines


def right_host(db, event, name):
    """Puts a found Event under who puts it on, by the database's own door (public.right_host): "changed", or "no page" when
    the card would show no host for that name. It keeps the name it replaced (judge_was), so no later read changes it again."""
    return db.rest("POST", "rpc/right_host", {"p_event": event["id"], "p_was": event["source_name"], "p_now": name})


def take_over(result, db=None, dry_run=False):
    """Gives each Event its own host's calendar lists that host's name, link and id (plan's hosts), after apply, which
    finds a listed row by the name and id it had. The host's next read is the row's own, and brings the rest: its place and
    its words. A host only its listing names (who_hosts) gives the name alone, and only when it has a page (right_host). One the
    database refuses is a line, never a reason to read the pages again: tomorrow's
    read tries it again."""
    lines = []
    for old, row in result.get("hosts", []):
        said = f"- Its own host now: {str(old['event_date'])[:10]} {old['title']} ({row['source_name']}, was {lister(old)})"
        if not dry_run:
            db = db or Supabase()
            try:
                if "source_uid" in row:
                    db.rest("PATCH", f"club_events?id=eq.{old['id']}&source_name=eq.{quote(old['source_name'])}",
                            {k: row[k] for k in ("source_name", "source_uid", "source_url")}, prefer="return=minimal")
                elif (got := right_host(db, old, row["source_name"])) != "changed":
                    said = (f"- Its host has no page in the app: {str(old['event_date'])[:10]} {old['title']} ({row['source_name']}, "
                            f"stays under {old['source_name']})" if got == "no page" else
                            f"[hosts] {old['title']} stays under {old['source_name']}: {got}")
            except DbError as e:
                said = f"[hosts] {old['title']} stays under {old['source_name']}: {' '.join(str(e).split())[:200]}"
        lines.append(said)
    return lines


def listed_in_db(db=None):
    return (db or Supabase()).rest("POST", "rpc/listed_for_writer", {})


def news_titles_in_db(db=None):
    """Every News's title and source, whatever its age or status, for long_headlines."""
    return (db or Supabase()).rest("GET", "board_items?select=title,source_name") or []


LINK_DAYS = 30  # how long a post's own link stays known after its News left the feed (repeat_of)
# A link to one post: a site's page can carry the next News too (Wandering Cow's advent calendar page, then its pies).
POST_LINK = re.compile(r"/(p|posts?|reel|permalink)/", re.I)


def news_in_db(now=None, db=None):
    """The News already in the app that the Town feed can still show (Chicago's now), with each one's link, status,
    created time and dates, for repeat_of; then, marked `gone`, the rest from the last LINK_DAYS that link to one post
    or are an outlet's story kept out of the Town feed (`staging` or `community`, BP app area-news 02, friends 34)."""
    now = now or datetime.now(LOCAL)
    since = (now - timedelta(NEWS_MOST)).replace(microsecond=0).isoformat()
    ask = "board_items?select=title,source_name,place_entry_id,source_url,status,created_at,published_at,posted_at,starts_at,ends_on,category,importance,team_ids"
    rows = (db or Supabase()).rest("GET", f"{ask}&status=eq.published&published_at=gte.{quote(since, safe=':')}") or []
    showing = [r for r in rows if now < news_lasts_until(r)]
    # Gone from the feed, or taken out, in the last LINK_DAYS: for repeat_of's link rule only.
    since = (now - timedelta(LINK_DAYS)).replace(microsecond=0).isoformat()
    # An Area news still waiting for its level (`staging`), or on Community alone: its story's link is its own.
    gone = [dict(r, gone=True) for r in (db or Supabase()).rest("GET", f"{ask}&created_at=gte.{quote(since, safe=':')}") or []
            if r not in showing and own_link(r.get("source_url"))
            and (POST_LINK.search(r.get("source_url") or "") or r.get("status") in ("staging", "community"))]
    return showing + gone


def history_in_db(items, today, db=None, before=None):
    """What told() and news_told() read a new News or Event beside: every host's News of the last NEWS_BACK days, whatever
    the status (BP app news 06); this read's places' Events (games aside) running from REPEAT_DAYS ago to REPEAT_AHEAD days
    ahead, whatever the status; and every other host's live Events from today on. `before`, a time with its offset: only
    rows made before it, to replay a morning."""
    # An Event's host too, for news_told (BP app backlog 79); a game's never asks.
    hosts = sorted({it["source_name"].strip() for it in items if isinstance(it, dict) and isinstance(it.get("source_name"), str)
                    and (it.get("kind") == "news" or it.get("kind") == "event" and not is_game(it))})
    if not hosts:
        return []
    places = sorted({p for p in map(lambda h: where(None, h), hosts) if p})
    listed = lambda values: quote(",".join('"' + v.replace('"', '') + '"' for v in values), safe=',"')
    who = f"or=(source_name.in.({listed(hosts)})" + (f",place_entry_id.in.({listed(places)})" if places else "") + ")"
    db = db or Supabase()
    made = f"&created_at=lt.{quote(local(before).isoformat(), safe=':')}" if before else ""
    # ponytail: PostgREST gives 1,000 rows at most, the newest here; 60 days are about 700 News in Dec 2026. Page it past that.
    news = db.rest("GET", "board_items?select=id,title,blurb,source_name,place_entry_id,status,created_at,published_at,"
                          f"posted_at,starts_at,ends_on,newsroom&created_at=gte.{(today - timedelta(NEWS_BACK)).isoformat()}"
                          f"{made}&order=created_at.desc&limit=1000") or []
    ask = "club_events?select=id,title,description,event_date,end_at,source_name,place_entry_id,status,sport,team_ids&kind=eq.event"
    until = f"&event_date=lte.{(today + timedelta(REPEAT_AHEAD)).isoformat()}{made}"
    events = db.rest("GET", f"{ask}&event_date=gte.{(today - timedelta(REPEAT_DAYS + 30)).isoformat()}{until}&{who}") or []
    have = {e.get("id") for e in events}
    events += [e for e in db.rest("GET", f"{ask}&status=eq.approved&sport=is.null&cancelled_at=is.null&event_date=gte.{today.isoformat()}"
                                         f"{until}&order=event_date&limit=1000") or [] if e.get("id") not in have]
    return news + [e for e in events if not is_game(e)]


def report(items, r):
    for i, (it, (what, detail)) in enumerate(zip(items, r["outcomes"])):
        it = it if isinstance(it, dict) else {}
        print(f"  {i + 1:>2} {what:<10} {str(it.get('start') or '')[:10]:<10}  "
              f"{str(it.get('title') or it.get('kind'))[:46]:<46} {detail}")
    counts = {}
    for what, _ in r["outcomes"]:
        counts[what] = counts.get(what, 0) + 1
    print(f"[judged] {len(items)} items: " + ", ".join(f"{n} {w}" for w, n in sorted(counts.items())))
    new = sum(1 for g in r["events"] if not g["old"])
    # Updated: only a listed Event the plan sends a change for (payloads); each says what changes.
    sent = [g for g in r["events"] if g["old"] and g["row"] and g.get("change")]
    print(f"[judged] the SQL would add {new} events, update {len(sent)} already listed, "
          f"add mentions to {len(r['events']) - new - len(sent)} more, and write {len(r['news'])} news")
    for g in sent:
        print(f"[change] {str(g['old']['event_date'])[:10]} {g['old']['title']!r}: "
              + "; ".join(f"{k} {g['old'].get(k)!r} -> {v!r}" for k, v in g["change"].items()))
    for o in r["cancelled"]:
        print(f"[cancelled] {str(o['event_date'])[:10]} {o['title']!r}: gone from its schedule, or its host cancelled it")
    for o in r["restored"]:
        print(f"[back on] {str(o['event_date'])[:10]} {o['title']!r}")
    for n in r["notes"]:
        print(f"[note] {n}")
    for n, candidates in r.get("ask", ()):
        print(f"[ask] {n['title']!r} ({n['source_name']}): same story as one of {len(candidates)} from its place? "
              "Not asked: it goes up")
    for g in r["events"]:
        if g["row"] and len(g["row"]["title"]) > TITLE_MAX and not is_game(g["row"]):
            print(f"[long title] {g['row']['title']!r}: over {TITLE_MAX}; give it a shorter one (title-and-place)")
    for n in r["news"]:
        if not headline_fits(n["title"]):
            print(f"[long title] {n['title']!r}: over its 2 lines; give it a shorter one (title-and-place)")


INTERESTS = ["live_music", "families_kids", "bars", "markets", "art_theater", "watch_sports"]
TODAY = date(2026, 10, 14)


def t_long_titles_shortened_and_kept():
    chapel = item(title="Anniversary of the Dedication of Sacred Heart Chapel", source_uid="sisters:1")
    hockey = item(title="Sartell-Sauk Rapids Girls Hockey vs Fergus Falls", source_uid="mshsl:9",
                  game={"sport": "Girls Hockey", "teams": ["Sartell-Sauk Rapids", "Fergus Falls"]})
    party = item(title="Vikings vs Colts on the Big Screen at Neighbors", source_uid="bar:1", interest="watch_sports")
    assert long_titles([chapel, hockey, party, item()]) == [chapel["title"], party["title"]], \
        "every title over 40 is listed but a game's, which names both teams (event-of-the-day 03); a bar's showing is no game"
    night = item(title="Cathedral Boys Hockey vs Holy Family Catholic: Senior Night", source_uid="x:1", interest="watch_sports")
    assert long_titles([night]) == [] and run([night])["events"][0]["row"]["title"] == night["title"], "a named game keeps its name"
    # One rule for a judged item and a listed row: a row whose teams nobody has added has no sport.
    row = lambda title, category="watch_sports", sport=None: {"title": title, "category": category, "sport": sport}
    assert [is_game(row(t)) for t in ("Boys Basketball vs Willmar · C-squad", "CSB Soccer vs Hamline: Senior Night",
                                      "SJU Wrestling vs North Country Open", "SJU Soccer vs TBD: MIAC Quarterfinals",
                                      "Central Lakes Conference Swim Meet")] == [True, True, False, True, False]
    assert not is_game(row("Vikings vs Colts Game Day", "dining")) and is_game(row("Apollo game", sport="Volleyball"))
    short = {chapel["title"]: "Sacred Heart Chapel Anniversary"}
    assert run([chapel])["events"][0]["row"]["title"] == chapel["title"], "no short one given: as written"
    got = plan([chapel], [], TODAY, INTERESTS, titles=short)["events"][0]["row"]["title"]
    assert got == "Sacred Heart Chapel Anniversary", got
    # Listed short already: not asked again, and its source's long title doesn't undo it.
    old = listed(title="Sacred Heart Chapel Anniversary", event_date="2026-10-24", start_time="4 PM",
                 location="Milk & Honey Ciders", source_name="Milk & Honey Ciders", source_uid="sisters:1")
    assert long_titles([chapel], [old]) == []
    assert run([chapel], [old])["events"][0]["row"]["title"] == "Sacred Heart Chapel Anniversary"
    # A game listed before it named both teams takes its long title, on its own row, and once: the next read of the same
    # schedule changes nothing and adds nothing (BP app event-of-the-day 04).
    was = dict(old, title="Girls Hockey vs Fergus Falls", source_uid="mshsl:9", category="watch_sports")
    got = run([hockey], [was])["events"]
    assert [(g["id"], g["row"]["title"]) for g in got] == [(was["id"], hockey["title"])], got
    again = run([hockey], [dict(was, title=hockey["title"])])["events"]
    assert [(g["id"], g["row"]["title"], "title" in (g["change"] or {})) for g in again] == [(was["id"], hockey["title"], False)], again
    gone = dict(was, status="rejected", review_reason="other", team_ids=got[0]["row"].get("team_ids"))
    for title in (hockey["title"], "Sartell Girls Hockey vs Fergus Falls"):  # a double taken out stays out, its new title long or short
        out = run([dict(hockey, title=title)], [gone])["events"]
        assert [(g["row"]["title"], g["row"]["status"]) for g in out] == [(was["title"], "rejected")], out
    for changed in ({"team_ids": ["another", "team"]}, {"review_reason": "wrong_title"}):  # who plays, or the wrong title itself: another look
        out = run([hockey], [dict(gone, **changed)])["events"]
        assert [g["row"]["status"] for g in out] == ["pending"], (changed, out)


def t_news_titles_fit_their_two_lines():
    # Real titles, wrapped on the phone in 234 pt (BP app inside-cards 13): 38 characters filling both lines to 0.2 pt
    # of the edge, and 36 needing 1.3 pt more for its last word. A count of characters can't tell them apart.
    at, over = "Johnnies football home opener, Sept. 5", "Pumpkin Crafted Cold Brew at Caribou"
    assert headline_fits(at) and not headline_fits(over), "measured, not counted"
    assert headline_fits("Kennedy Community School") and not headline_fits("St. Joseph Community Food Shelf")
    assert not headline_fits("Supercalifragilisticexpialidocious"), "a word wider than a line never fits"
    news = lambda t: item(kind="news", title=t, start=None, category="business")
    assert long_headlines([news(over), news(at), news(over), item(title=over)]) == [over], \
        "each News past its 2 lines once; an Event keeps its 40 characters (long_titles)"
    listed = [{"title": over.upper(), "source_name": news(over)["source_name"]}]
    assert long_headlines([news(over)], listed) == [], "one in the app under its long title is re-read into its row"
    assert long_headlines([news(over)], [dict(listed[0], source_name="Someone Else")]) == [over], "another source's isn't"
    short = {over: "Pumpkin Cold Brew at Caribou"}
    assert len(short[over]) <= NEWS_TITLE_MAX and headline_fits(short[over])
    assert plan([news(over)], [], TODAY, INTERESTS, titles=short)["news"][0]["title"] == short[over]
    assert run([news(over)])["news"][0]["title"] == over, "no short one given: as written"
    # A short one is still its story's repeat (review of inside-cards 13): a home page's News is told by its title alone.
    county = lambda t: item(kind="news", title=t, start=None, category="road", source_name="Stearns County",
                            source_url="https://www.stearnscountymn.gov/")
    road, athlete = "County Road 75 closed 2 weeks for bridge repair", "SJU Athlete of the Week: Jane Doe, Cross Country"
    shorts = {road: "CR 75 closed for bridge work", athlete: "Athlete of the Week: Jane Doe"}
    r = plan([county(road), county(athlete)], [], TODAY, INTERESTS, titles=shorts)
    assert [n["title"] for n in r["news"]] == [road, athlete] and len(r["notes"]) == 2, \
        "a short title that drops a number or initials isn't taken"
    stored = lambda t: {"title": t, "source_name": "Stearns County", "place_entry_id": "stearns-county"}
    for before, now in (([stored(athlete)], {athlete: "SJU Athlete of the Week: Jane Doe"}),     # written long
                        ([stored("SJU Athlete of the Week: Jane Doe")], {athlete: "SJU Athlete: Jane Doe"}),
                        ([stored("SJU Athlete of the Week: Jane Doe")], {})):                   # no short one today
        r = plan([county(athlete)], [], TODAY, INTERESTS, titles=now, recent_news=before)
        assert outcome(r, 0) == "repeat", (before, now, r["outcomes"])
    import contextlib, io
    said = io.StringIO()
    with contextlib.redirect_stdout(said):
        report([news(over), news(at)], run([news(over), news(at)]))
    longs = [ln for ln in said.getvalue().splitlines() if ln.startswith("[long title]")]
    assert longs == [f"[long title] {over!r}: over its 2 lines; give it a shorter one (title-and-place)"], longs


def t_short_levels_kept_apart():
    """A lower level in its short form ("· MS", "· 8th", "· C-squad", as read_events writes a long
    game) is never that day's varsity game at the same place an hour on (smooth-mornings 06 review)."""
    at = dict(place="Kennedy Community School", area="game", interest="watch_sports", size="everyday")
    for varsity, lower in [("Girls Basketball vs Holdingford", "Girls Basketball vs Holdingford · MS"),
                           ("Boys Basketball vs Apollo", "Boys Basketball vs Apollo · C-squad"),
                           ("Girls Basketball vs Willmar", "Girls Basketball vs Willmar · 8th")]:
        two = [item(title=varsity, start="2026-10-23T19:00:00-05:00", source_name="Kennedy Community School", **at),
               item(title=lower, start="2026-10-23T18:00:00-05:00", source_name="Holdingford High School", **at)]
        assert len(run(two)["events"]) == 2, lower


def t_website_opens_a_page_for_people():
    # La Playette's list is data its page loads: the Website button opens the page (watch-every-place 51).
    got = run([item(source_name="The La Playette", source_url="https://laplayette.com/api/trpc/events.list")])["events"][0]
    assert got["row"]["source_url"] == "https://laplayette.com/", got["row"]["source_url"]
    assert person_page("https://example.org/x ") == "https://example.org/x", "a link with no page stays as it is"
    # Bad Habit's Trivia Ninjas linked "badhabitbrewing.com", a site that does not exist; the brewery's calendar is
    # badhabitbeer.com/events (BP app town-data-loop, 2026-12-25). Another site's front page is no link of the post's own.
    bad = dict(source_name="Bad Habit Brewing", place="Bad Habit Brewing", source_url="https://badhabitbrewing.com")
    assert run([item(**bad)])["events"][0]["row"]["source_url"] == "https://www.badhabitbeer.com/events"
    news = run([item(**bad, kind="news", title="New Year's Day hours: 12-10", category="business", start=None, end=None)])
    assert news["news"][0]["source_url"] == "https://www.badhabitbeer.com/events", news["news"][0]["source_url"]
    assert person_page("https://www.facebook.com/events/1/", "Bad Habit Brewing") == "https://www.facebook.com/events/1/"
    assert person_page("https://www.badhabitbeer.com/", "Bad Habit Brewing") == "https://www.badhabitbeer.com/", "its own home"
    assert person_page("https://www.stearnscountymn.gov/", "Stearns County") == "https://www.stearnscountymn.gov/", "a page it names"
    assert person_page("https://x-2027.eventbrite.com", "Bad Habit Brewing") == "https://x-2027.eventbrite.com", "a subdomain"


def t_price_kept_whole():
    # The Event page shows a price whole, on as many lines as it needs: cut at 60, Outdoor U's lost its nonmembers' (53).
    p = "Free for Outdoor U members and CSB+SJU students; $10 per person or $20 per family for nonmembers"
    assert run([item(price=p)])["events"][0]["row"]["price"] == p


def t_description_cut_at_a_word():
    long = "word " * 300
    got = run([item(blurb=long)])["events"][0]["row"]["description"]
    assert len(got) <= 1000 and got.endswith("word…"), got[-20:]
    # Over 1,000: ends at the last whole sentence, never at "St." or "p.m." (watch-every-place 61).
    told = "Mass at St. Joseph at 7 p.m. Then supper. " * 40
    got = run([item(blurb=told)])["events"][0]["row"]["description"]
    assert len(got) <= 1000 and got.endswith("Then supper."), got[-30:]
    assert clip("Come at 7 p.m. " + "x " * 15, 30) == "Come at 7 p.m." + " x" * 6 + "…"  # no end but p.m.: a word cut
    assert clip("Meet Fr. Ruff. " + "y " * 20, 30) == "Meet Fr. Ruff." + " y" * 6 + "…"  # end in the first half: too short
    assert clip("One two. Meet at St. Paul. Bring a chair and a friend", 40) == "One two. Meet at St. Paul."
    assert clip("Is it holy?.. Yes, it is. And more words here", 30) == "Is it holy?.. Yes, it is."
    assert run([item(blurb="  Bring a chair.\n")])["events"][0]["row"]["description"] == "Bring a chair."
    assert run([item(blurb=None)])["events"][0]["row"]["description"] is None


def t_gender_only_as_a_page_says():
    # Who it's for by gender (BP app town-feed 52): onboarding's two answers, nothing for anything else.
    for words, want in {"women": "female", "Men": "male", "female": "female", "": None, None: None,
                        "girls": None, "everyone": None, "women and men": None}.items():
        assert gender_of(words) == want, (words, gender_of(words), want)
    assert run([item(gender="women")])["events"][0]["row"]["gender"] == "female"
    assert run([item()])["events"][0]["row"]["gender"] is None


def t_ages_only_as_a_source_says():
    # Who it's for by age (BP app inside-cards 30): the LEGO box's "21+", or a range; nothing for "all ages" or a guess.
    said = {"21+": "21+", "adults 21+ only": "21+", "21 and over": "21+", "ages 10 and up": "10+", "18 & older": "18+",
            "ages 6 to 14": "Ages 6–14", "6-14": "Ages 6–14", "Ages 6–14": "Ages 6–14", "12 and under": "Ages 12 and under",
            "all ages": None, "family friendly": None, "": None, None: None, "6 to 99": None, "14-6": None,
            "grades 6-8": None, "kids 12 and under free": None, "$8 seniors 65+": None, "100+": None}
    for words, want in said.items():
        assert ages_of(words) == want, (words, ages_of(words), want)
    assert run([item(ages="adults 21+ only")])["events"][0]["row"]["ages"] == "21+"
    assert run([item()])["events"][0]["row"]["ages"] is None


def t_made_with_other_businesses():
    # Two businesses, one Event (BP app town-feed 58): the places social.collabs found go on the row, 2 at most.
    assert run([item(collabs=["milk-and-honey-ciders"])])["events"][0]["row"]["collab_entry_ids"] == ["milk-and-honey-ciders"]
    assert run([item(collabs=["a", "", None, "b", "c"])])["events"][0]["row"]["collab_entry_ids"] == ["a", "b"]
    assert run([item()])["events"][0]["row"]["collab_entry_ids"] == []


def t_all_day_run_keeps_its_last_day():
    week = item(start="2026-11-09", end="2026-11-14", all_day=True, title="Festival of Cultures")
    row = run([week])["events"][0]["row"]
    assert row["all_day"] and row["end_at"] == "2026-11-15T00:00:00-06:00", row
    assert run([dict(week, end="2026-11-09")])["events"][0]["row"]["end_at"] is None, "one day is no run"
    kiln = run([item(title="Kiln Firing", start="2026-10-16T16:00:00-05:00", end="2026-10-25")])["events"][0]["row"]
    assert kiln["end_at"] == "2026-10-26T00:00:00-05:00" and kiln["start_time"] == "4 PM", "a timed run ends after its last day"


def t_city_meeting_end_and_place():
    meeting = item(title="City Council Meeting", start="2026-11-02T18:00:00-06:00", end="2026-11-02T23:59:00-06:00",
                   place="St. Joseph, MN 56374", source_name="City of St. Joseph", interest=None)
    row = run([meeting])["events"][0]["row"]
    assert row["end_at"] is None and row["location"] == "City Hall", row
    concert = item(title="Christmas Concert", start="2026-12-06T18:00:00-06:00", end="2026-12-06T18:00:00-06:00")
    assert run([concert])["events"][0]["row"]["end_at"] is None, \
        "an end at its start says none: the card would leave the Town feed as it begins (the diocesan paper's)"
    assert run([meeting])["events"][0]["row"]["start_time"] == "6 PM"
    assert run([dict(meeting, title="Park Board Meeting")])["events"][0]["row"]["location"] is None
    assert run([item(place="")])["events"][0]["row"]["location"] is None, "only the city's own meetings"


def t_show_joins_only_its_run():
    copy = listed(title="Reflection: Selected Works", event_date="2026-10-24", start_time="4 PM", status="rejected",
                  review_reason="other", location="Milk & Honey Ciders, 11738 County Road 51",
                  source_name="Milk & Honey Ciders", source_uid="4758905")
    show = item(title="Reflection: Selected Works", end="2026-12-15", source_uid="run:Reflection: Selected Works")
    r = run([show], [copy])
    assert [g["row"]["source_uid"] for g in r["events"]] == ["run:Reflection: Selected Works"], \
        "a show's read is its run, never a day's old copy (town-feed 62)"
    assert not any("kept apart" in n for n in r["notes"]), r["notes"]


def t_show_under_a_new_name_is_one():
    """loopholes 21: the College's page reads "Bréagán Art Exhibition" from the day it reads it, beside the campus
    calendar's "Bréagán" open since Oct 3, and a copy taken out the day before."""
    run_end = "2026-12-18T00:00:00-06:00"
    live = listed(title="Bréagán", event_date="2026-10-03", end_at=run_end, start_time="2 PM",
                  location="Alice R. Rogers and Target Galleries, Collegeville", source_name="CSB SJU Campus Events",
                  source_uid="run:Bréagán")
    taken = listed(id="22222222-2222-2222-2222-222222222222", title="Bréagán Art Exhibition", event_date="2026-10-13",
                   end_at=run_end, start_time=None, all_day=True, location="SJU, Collegeville",
                   source_name="College of Saint Benedict", source_uid="page:2026-10-13:ag-art-br-exhibition",
                   status="rejected", review_reason="other")
    read = item(title="Bréagán Art Exhibition", start="2026-10-14", end="2026-12-17", all_day=True,
                place="SJU, Collegeville", town="Collegeville", area="campus", source_name="College of Saint Benedict",
                source_url="https://bit.ly/4zGPjqB")
    r = run([read], [live, taken])
    [g] = [g for g in r["events"] if g["items"]]
    assert g["id"] == live["id"] and g["row"] is None and outcome(r, 0) == "merged", (g["id"], g["row"], r["outcomes"])
    assert any(m.get("new") and m["source_name"] == "College of Saint Benedict" for m in g["mentions"]), g["mentions"]
    alone = run([read], [taken])["events"][0]  # read the next day: a day apart joins by same_event too
    assert alone["id"] == taken["id"] and alone["status"] == "rejected" and alone["row"] is None, \
        "a copy taken out stays out under a new id"
    alone = run([read], [dict(taken, event_date="2026-10-11")])["events"][0]  # three days on, as Nov 13 and 16
    assert alone["id"] == taken["id"] and alone["status"] == "rejected" and alone["row"] is None, alone["status"]
    reception = item(title="Gallery Reception for Bréagán", start="2026-10-16T17:00:00-05:00",
                     end="2026-10-16T19:00:00-05:00", place="Alice R. Rogers and Target Galleries, Collegeville",
                     town="Collegeville", area="campus", source_name="CSB SJU Campus Events", source_uid="4724044")
    r = run([reception], [live])
    assert outcome(r, 0) == "published", "one night named for the show is its own Event"
    assert outcome(run([dict(read, end="2027-03-01", title="Winter Art Exhibition")], [live]), 0) == "published"


def t_a_shows_nights_replace_its_run():
    """watch-every-place 80: the Prep's theatre page gave "March 4-7" with no times, one run; its nights come with theirs in
    January, and the season page keeps the bare days, so both are read again and again."""
    at = {"place": "Weber Center", "town": "Collegeville", "area": "announced", "source_name": "St. John's Prep", "source_uid": None}
    show = lambda day, **kw: item(title="Every Brilliant Thing", start=f"2026-10-{day}T19:00:00-05:00", end=None,  # noqa: E731
                                  source_url="https://sjprep.net/events", **at, **kw)
    run_ = item(title="Every Brilliant Thing", start="2026-10-22", end="2026-10-25", source_url="https://sjprep.net/theatre/", **{**at, "all_day": True})
    row = lambda day, **kw: listed(**{"title": "Every Brilliant Thing", "event_date": f"2026-10-{day}", "start_time": "7 PM", "end_at": None,  # noqa: E731
                                      "location": "Weber Center, Collegeville", "source_name": "St. John's Prep", "id": f"e{day}",
                                      "source_uid": f"page:2026-10-{day}T1900:x", "source_url": "https://sjprep.net/events", **kw})
    whole = row(22, all_day=True, start_time=None, end_at="2026-10-26T00:00:00-05:00", source_uid="page:2026-10-22:x")

    def after(items, rows):  # every Event the app then shows: (day, time, whether it is a run)
        got = {r["source_uid"]: {**r} for r in rows}
        for g in run(items, rows)["events"]:
            if g["row"]:
                key = g["old"]["source_uid"] if g["old"] else g["row"]["source_uid"]
                got[key] = {**got.get(key, {}), **((g["change"] if g["old"] else g["row"]) or {})}
        assert not any(r["all_day"] and r["start_time"] for r in got.values()), "a night still says all day"
        return sorted(((str(r["event_date"])[8:10], r["start_time"], bool(r["end_at"])) for r in got.values()), key=str)
    nights = [(d, "7 PM", False) for d in ("22", "23", "24", "25")]
    for order in ([run_, *map(show, range(22, 26))], [*map(show, range(22, 26)), run_], [*map(show, range(22, 26))]):
        assert after(order, [whole]) == nights, after(order, [whole])
        assert after(order, []) == nights, after(order, [])
    assert after([run_], [row(d) for d in range(22, 26)]) == nights, "the bare days, read again after the nights, put the run back"
    # The review's cases (2026-12-29): nights on some of its days, at another place, for other people, or in a neighbour's own
    # post are not this run's. Each reads as it did before this rule, and a run no night begins with stays.
    for what, kw in (("some days", {}), ("place", {"location": "Colts Academy, St. Joseph"}), ("host", {"source_name": "Kennedy Community School"}),
                     ("audience", {"followers_only": True}), ("neighbour", {"found": False})):
        cases = (([run_], [row(d, **kw) for d in (22, 23, 24, 25)[:4 if kw else 3]]), ([show(23), show(24)], [{**whole, **kw}]),
                 ([*map(show, (23, 24, 25))], [{**whole, **kw}]))
        got = [after(*c) for c in cases]
        rule, globals()["its_nights"] = its_nights, lambda *a: []
        try:
            assert got == [after(*c) for c in cases], (what, got)
        finally:
            globals()["its_nights"] = rule
        assert ("22", None, True) in got[1] and ("22", None, True) in got[2], (what, got)
    # A show open for weeks with two evenings of its name, and one reception, stay beside it.
    long = item(title="Every Brilliant Thing", start="2026-10-22", end="2026-12-15", source_url="https://sjprep.net/theatre/", **{**at, "all_day": True})
    weeks = row(22, all_day=True, start_time=None, end_at="2026-12-16T00:00:00-06:00", source_uid="page:2026-10-22:x")
    for order, rows in (([long, show(23), show(24)], []), ([show(23), show(24), long], []), ([show(23), show(24)], [weeks]), ([show(23), show(24), long], [weeks])):
        assert len(after(order, rows)) == 3, (len(order), bool(rows), after(order, rows))
    assert len(after([show(23)], [whole])) == 2


def item(**kw):
    base = {"kind": "event", "title": "Plant Bingo", "start": "2026-10-24T16:00:00-05:00",
            "end": "2026-10-24T18:30:00-05:00", "all_day": False,
            "place": "Milk & Honey Ciders, 11738 County Road 51", "town": "St. Joseph", "area": "town",
            "source_name": "Milk & Honey Ciders", "source_url": "https://www.milkandhoneyciders.com/events",
            "trust": "official", "sure": True, "size": "notable", "interest": "bars",
            "blurb": "Plant bingo for Angel Reins Stable, $30."}
    base.update(kw)
    return base


def listed(**kw):
    base = {"id": "11111111-1111-1111-1111-111111111111", "status": "approved", "title": "Banff Mountain Film Festival",
            "event_date": "2026-12-04", "start_time": "7 PM", "all_day": False, "location": "Saint John's University",
            "source_name": "CSB SJU Outdoor U", "source_uid": "board:f2c7", "shows_from": "2026-11-06",
            "review_reason": None, "found": True, "description": None, "about_written_at": None, "source_words": None,
            "judge_was": {}}
    base.update(kw)
    return base


def run(items, existing=()):
    return plan(items, list(existing), TODAY, INTERESTS)


def outcome(r, i):
    return r["outcomes"][i][0]


def t_event_or_news():
    r = run([item(), item(kind="news", title="St. Joseph office closed", start=None, category="business", blurb=None)])
    assert [g["row"]["title"] for g in r["events"]] == ["Plant Bingo"], r["events"]
    assert [n["title"] for n in r["news"]] == ["St. Joseph office closed"], r["news"]
    assert r["news"][0]["category"] == "business" and r["news"][0]["status"] == "published"
    assert outcome(r, 0) == "published" and outcome(r, 1) == "news"
    # News matches neighbours by its interest and shows its place's logo (town-feed 35).
    assert r["news"][0]["interests"] == ["bars"] and r["news"][0]["place_entry_id"] == "milk-and-honey-ciders", r["news"]
    r = run([item(kind="news", title="Pumpkin latte", start=None, category="business", interest="lattes")])
    assert r["news"][0]["interests"] is None and "'lattes' is not on the list" in r["notes"][0], r


def t_official_one_mention():
    r = run([item()])
    g = r["events"][0]
    assert g["status"] == g["row"]["status"] == "pending" and len(g["mentions"]) == 1, g
    row = g["row"]
    assert (row["event_date"], row["start_time"], row["all_day"]) == ("2026-10-24", "4 PM", False), row
    assert row["end_at"] == "2026-10-24T18:30:00-05:00" and row["source_uid"].startswith("page:2026-10-24"), row


def t_everything_kept_goes_live():
    """Jesse, 2026-10-26: "only hold back if its the exact same". Secondhand or unsure, it is written; an Event then
    waits for its check, which alone puts it live (event_check.py; watch-every-place 92)."""
    one = item(source_name="Newsleaders", trust="secondhand", source_url="https://thenewsleaders.com/a")
    r = run([one, item(kind="news", title="Shop hours change", start=None, trust="secondhand", sure=False)])
    assert payloads(r)["p_events"][0]["status"] == "pending" and outcome(r, 0) == "published", r["outcomes"]
    assert r["news"][0]["status"] == "published" and outcome(r, 1) == "news", r["outcomes"]
    assert run([dict(one, trust="squishy")])["events"][0]["mentions"][0]["trust"] == "squishy"
    # One still waiting stays so on its next mention, and its source's newer time still lands on it.
    waiting = listed(status="pending", title="Plant Bingo", event_date="2026-10-24", start_time="4 PM",
                     location="Milk & Honey Ciders", source_name="Newsleaders", source_uid="page:x",
                     mentions=[{"source_name": "Newsleaders", "source_uid": "page:x", "trust": "secondhand", "sure": True}])
    r = run([item(title="Plant Bingo night", start="2026-10-24T16:30:00-05:00")], [waiting])
    g = r["events"][0]
    assert g["id"] == waiting["id"] and g["status"] == "pending" and payloads(r)["p_upgrades"] == [], g
    assert outcome(r, 0) == "merged" and "stays pending" in r["outcomes"][0][1], r["outcomes"]
    assert all("status" not in e for e in payloads(r)["p_events"]), "a re-read never sends a status"


def t_news_repeat_left_out():
    """The week of 2026-10-22: Thanksgiving orders three times, the Cloudy collection twice."""
    flour = dict(kind="news", start=None, category="business", source_name="Flour & Flower Bakery",
                 source_url="https://facebook.com/flourandflowerbakery")
    recent = [{"title": "Thanksgiving pre-orders are open", "source_name": "Flour & Flower Bakery",
               "place_entry_id": "flour-and-flower"},
              {"title": "Comfort With a Chance of Cloudy collection", "source_name": "White Peony Boutique",
               "place_entry_id": "boutique-peony-white"},
              {"title": "Flavor of the Week: Pumpkin Pie", "source_name": "The Wandering Cow",
               "place_entry_id": "cow-wandering"}]
    r = plan([item(title="Thanksgiving orders open at Flour & Flower", **flour),
              item(title="Thanksgiving orders open", **flour),
              item(title="Cloudy collection is back", **dict(flour, source_name="White Peony Boutique")),
              item(title="Flavor of the Week: Malt Amore", **dict(flour, source_name="The Wandering Cow")),
              item(title="No pizza Monday", **flour),
              item(title="Thanksgiving orders open", **dict(flour, source_name="Milk & Honey Ciders")),
              item(title="CSB Athlete of the Week", **flour), item(title="SJU Athlete of the Week", **flour),
              item(title="Cloudy collection launches Oct 25", **dict(flour, source_name="White Peony Boutique")),
              item(title="Closed Saturday Oct 24", **flour), item(title="Closed Saturday Oct 31", **flour)],
             [], TODAY, INTERESTS, recent_news=recent)
    assert [outcome(r, i) for i in range(11)] == ["repeat", "repeat", "repeat", "news", "news", "news", "news", "news",
                                                  "repeat", "news", "news"], r["outcomes"]
    assert "Thanksgiving pre-orders are open" in r["outcomes"][0][1]


def t_a_weekly_repost_past_the_feed_is_a_repeat():
    """BP app backlog 56: the same ask a week and a minute later, its first copy just gone from the Town feed, is held
    back while REPEAT_DAYS reach it; a published News past REPEAT_DAYS isn't in history, so it shows again."""
    today = date(2026, 12, 13)
    legion = dict(kind="news", start=None, end=None, category="community", source_name="American Legion Post 328",
                  source_url="https://www.johnkuebelbeckpost328.org/")
    first = {"title": "Gift Bag Donations for the VA", "source_name": "American Legion Post 328",
             "place_entry_id": where(None, "American Legion Post 328"), "status": "published",
             "created_at": "2026-12-06T12:16:50+00:00", "published_at": "2026-12-06T12:16:50+00:00"}
    again = [item(title="Legion needs gift bags", **legion)]
    r = plan(again, [], today, INTERESTS, recent_news=[], history=[first])
    assert outcome(r, 0) == "repeat" and "Gift Bag Donations for the VA" in r["outcomes"][0][1], r["outcomes"]
    assert outcome(plan(again, [], today, INTERESTS, recent_news=[], history=[]), 0) == "news", "past 14 days: new"
    week = lambda title, made: {**first, "title": title, "created_at": made, "published_at": made}
    pick = [item(title="Morris is CSB Athlete of the Week", **legion)]
    assert outcome(plan(pick, [], today, INTERESTS, history=[week("CSB Athlete of the Week and MIAC All-Playoff Team",
                                                                   "2026-12-08T12:00:00+00:00")]), 0) == "news", "next week's pick"
    assert outcome(plan(pick, [], today, INTERESTS, history=[week("CSB Athlete of the Week: Morris",
                                                                   "2026-12-12T12:00:00+00:00")]), 0) == "repeat", "this week's"
    other = [item(title="Fish fry Friday", **legion)]
    assert outcome(plan(other, [], today, INTERESTS, recent_news=[], history=[first]), 0) == "news", "another ask"


def t_a_news_still_showing_is_asked_about():
    """BP app learning-loops, ledger 421: Granite City Gymnastics' "Spring gymnastics signup Feb 15" (Nov 30, in the
    Town feed to Dec 30) went up again on Dec 17 as "Spring gymnastics opens Feb 15". The words share one word, and the
    model never saw it: 17 days is past REPEAT_DAYS. Every News of the last NEWS_BACK days is put beside it now, one gone
    from the feed too: Stencel's All-America came again 34 days on (BP app news 06). An older one isn't."""
    today, gym = date(2026, 12, 17), "Granite City Gymnastics"
    first = {"title": "Spring gymnastics signup Feb 15", "blurb": "Session runs March 8 to May 22.", "source_name": gym,
             "place_entry_id": where(None, gym), "status": "published", "created_at": "2026-11-30T12:15:52+00:00",
             "published_at": "2026-11-30T12:15:52+00:00", "starts_at": "2027-02-15T00:00:00-06:00", "ends_on": "2027-05-22"}
    again = [item(kind="news", title="Spring gymnastics opens Feb 15", blurb="Session runs Mar 8 to May 22.", start=None, end=None,
                  category="community", source_name=gym, source_url="https://www.granitecitygymnastics.com/schedule.html")]
    r = plan(again, [], today, INTERESTS, recent_news=[first], history=[first])
    assert [[c["title"] for c in cs] for _, cs in r["ask"]] == [["Spring gymnastics signup Feb 15"]], r["ask"]
    gone = dict(first, ends_on=None, starts_at=None)  # its week is over
    asked_of = lambda row: plan(again, [], today, INTERESTS, recent_news=[], history=[row])["ask"]
    old = "2026-10-17T12:00:00+00:00"
    assert asked_of(gone) and not asked_of(dict(gone, created_at=old, published_at=old)), "60 days back, and no further"


def t_another_hosts_news_is_asked_about():
    """BP app news 06: St. Cloud LIVE told Feeney's Walter Camp award two days after SJU did (2026-12-27), and The House
    told the Fat Cat Pizzeria opening that was an Event already. A host's News is asked beside another's News or Event
    that shares two title words with it, never one that shares a single word."""
    today = date(2026, 12, 27)
    sju = {"title": "Feeney named top D-III player", "source_name": "SJU Athletic Activities", "status": "published",
           "place_entry_id": where(None, "SJU Athletic Activities"), "created_at": "2026-12-24T01:37:00+00:00"}
    fat = {"title": "Fat Cat Pizzeria Grand Opening", "source_name": "Fat Cat Pizzeria", "status": "approved",
           "place_entry_id": None, "event_date": "2027-01-02", "end_at": None}
    news = dict(kind="news", start=None, end=None, category="business")
    r = plan([item(title="Feeney is D-III Player of the Year", source_name="St. Cloud LIVE", **news,
                   source_url="https://www.stcloudlive.com/a"),
              item(title="Fat Cat Pizzeria opening", source_name="The House Food & Tap", **news, source_url="https://www.instagram.com/p/Dh1/"),
              item(title="Player piano at Krewe", source_name="Krewe", **news, source_url="https://www.instagram.com/p/Dh2/")],
             [], today, INTERESTS, history=[sju, fat])
    assert {n["title"]: [c["title"] for c in cs] for n, cs in r["ask"]} == {
        "Feeney is D-III Player of the Year": [sju["title"]], "Fat Cat Pizzeria opening": [fat["title"]]}, r["ask"]
    assert ", from SJU Athletic Activities." in repeat_questions(r["ask"], today), "another host's News says whose it is"


def t_a_repeat_is_asked_about():
    """BP app smooth-mornings 16, the morning of 2026-11-09: three repeats the word rules let through. A News its words
    don't settle is asked about beside what its place has (News whatever their status, Events running near today); the
    model's answer holds it back, and a take-out's words stand against the next wording."""
    today = date(2026, 11, 9)
    stamp = lambda days: (datetime.combine(today, time(8), LOCAL) - timedelta(days)).isoformat()
    peony = dict(kind="news", start=None, end=None, category="business", source_name="White Peony Boutique",
                 source_url="https://www.instagram.com/p/Dff4ydQkZrJ/")
    table = dict(peony, source_name="The North Table", source_url="https://www.instagram.com/p/Dffql_QGEVL/")
    soon = {"title": "Closing for the Season Soon", "blurb": "Open for now.", "source_name": "The North Table",
            "place_entry_id": where(None, "The North Table"), "status": "published", "created_at": stamp(3)}
    giving = {"title": "12 Days of Giving", "description": "A new deal each day.", "event_date": "2026-11-09",
              "end_at": "2026-11-20T23:59:00-06:00", "source_name": "White Peony Boutique", "status": "approved",
              "place_entry_id": where(None, "White Peony Boutique")}
    twinkle = {"title": "Twinkle & Toast holiday collection", "source_name": "White Peony Boutique", "status": "archived",
               "place_entry_id": where(None, "White Peony Boutique"), "created_at": stamp(2)}
    old_news = dict(soon, title="Pumpkin latte is back", created_at=stamp(15))
    far = dict(giving, title="Spring sale", event_date="2027-03-01", end_at=None)
    history = [soon, giving, twinkle, old_news, far]
    items = [item(title="12 Days of Giving, Nov 9-20", **peony), item(title="The North Table closes for the winter", **table),
             item(title="Twinkle & Toast holiday collection", **dict(peony, source_url="https://www.instagram.com/p/Dfe0FKWjzfs/")),
             item(title="Soft Luxe Collection drops Friday", **dict(peony, source_url="https://www.instagram.com/p/DfNew/"))]
    r = plan(items, [], today, INTERESTS, recent_news=[soon], history=history)
    assert [outcome(r, i) for i in range(4)] == ["news", "news", "repeat", "news"], r["outcomes"]
    assert "(taken out)" in r["outcomes"][2][1], "a take-out's words stand"
    asks = r["ask"]
    assert [n["title"] for n, _ in asks] == ["12 Days of Giving, Nov 9-20", "The North Table closes for the winter",
                                             "Soft Luxe Collection drops Friday"], asks
    assert [c["title"] for c in asks[0][1]] == ["12 Days of Giving", "Twinkle & Toast holiday collection"], \
        "the most words shared first, then News newest first and Events near today; not another place's " \
        "or a far Event"
    assert "12 Days of Giving, Nov 9-20" in [c["title"] for c in asks[2][1]], "this morning's own News count too"
    text = repeat_questions(asks, today)
    assert "## News 2, posted by The North Table: The North Table closes for the winter." in text, text
    assert "  1. News written Nov 6: Closing for the Season Soon. Open for now." in text, text
    assert repeat_questions(asks[1:], today, 2).count("## News ") == 2 and "## News 2, posted by The North Table" in \
        repeat_questions(asks[1:], today, 2), "a later batch numbers on"
    assert "  1. Event, Nov 9 to Nov 20: 12 Days of Giving. A new deal each day." in text, text
    assert "News goes up Nov 20: Closed" in repeat_questions([(asks[1][0], [dict(soon, title="Closed", published_at=
                                                                            "2026-11-20T00:00:00-06:00")])], today)
    got = same_story('{"news": 1, "same_as": 1, "title": "12 Days of Giving"}\nprose\n'
                     '{"news": 2, "same_as": 1, "title": "Closing for the season soon"},\n{"news": 3, "same_as": 9}\n'
                     '{"news": 7, "same_as": 1}', asks)
    assert {k: v and v["title"] for k, v in got.items()} == {1: "12 Days of Giving", 2: "Closing for the Season Soon", 3: None}, got
    assert same_story('{"news": 1, "same_as": 2, "title": "12 Days of Giving"}', asks) == {1: None}, "the next row's number"
    asked = {repeat_key(n): got.get(i) for i, (n, _) in enumerate(asks, 1)}
    r = plan(items, [], today, INTERESTS, recent_news=[soon], history=history, asked=asked)
    assert [outcome(r, i) for i in range(4)] == ["repeat", "repeat", "repeat", "news"] and not r["ask"], r["outcomes"]
    assert "the same story as 'Closing for the Season Soon' (the model says)" in r["outcomes"][1][1], r["outcomes"][1]
    # Titles shortened in judged.jsonl after the questions were laid out keep their answers by the post (watch-every-place 52).
    paged = [dict(it, page=f"instagram-{i}") for i, it in enumerate(items)]
    asks = plan(paged, [], today, INTERESTS, recent_news=[soon], history=history)["ask"]
    asked = {page_key(n): got.get(i) for i, (n, _) in enumerate(asks, 1)}
    r = plan([dict(it, title=it["title"].split(",")[0] + "!") for it in paged], [], today, INTERESTS, recent_news=[soon],
             history=history, asked=asked)
    assert [outcome(r, i) for i in range(4)] == ["repeat", "repeat", "repeat", "news"] and not r["ask"], r["outcomes"]
    assert page_key({"source_name": "Sal's"}) is None and not any("page" in n for n in r["news"]), "page is never written"
    assert not plan(items, [], today, INTERESTS)["ask"], "no history, nothing asked"


def t_a_news_is_held_back_only_when_two_helpers_agree():
    """BP app area-news 07, the morning of 2026-12-24: one helper held St. Cloud LIVE's "Buslee finds fit at CSB" back as
    its "BBBS receives $825,000 gift", another story. Two helpers read each batch now, and a News is held back only when
    both call it a repeat (Two-checks, rule `both`), as the first's row; a null or a helper with no line lets it go up."""
    today = date(2026, 12, 24)
    live = lambda title: {"title": title, "source_name": "St. Cloud LIVE", "created_at": "2026-12-24T06:18:40-06:00"}
    asks = [(live("Buslee finds fit at CSB"), [live("BBBS receives $825,000 gift"), live("Sartell tops ROCORI 64-51")]),
            (live("A second question"), [live("BBBS receives $825,000 gift")])]
    assert "## News 1, posted by St. Cloud LIVE: Buslee finds fit at CSB.\n  1. News written Dec 24: BBBS receives $825,000 gift." \
        in repeat_questions(asks, today)
    yes, no = '{"news": 1, "same_as": 1, "title": "BBBS receives $825,000 gift"}', '{"news": 1, "same_as": null}'
    other, rows = '{"news": 1, "same_as": 2, "title": "Sartell tops ROCORI 64-51"}', []
    assert same_story_both(yes, yes, asks) == {1: asks[0][1][0]}, "both name the row: held back"
    assert same_story_both(yes, no, asks) == {1: None} == same_story_both(no, yes, asks) == same_story_both(no, no, asks), \
        "one says null: it goes up"
    assert same_story_both(yes, other, asks, ["k", "l"], rows.append) == {1: asks[0][1][0]}, \
        "both call it a repeat, of two rows: held back as the first's"
    assert same_story_both(yes, no, asks, ["k", "l"], rows.append) == {1: None}
    assert rows == [{"agent": "repeat check", "item": "k", "settle": "both", "answers": [True, True], "down": 0,
                     "verdict": True, "split": False},
                    {"agent": "repeat check", "item": "l", "settle": "both", "answers": [], "down": 2, "verdict": None,
                     "split": False},
                    {"agent": "repeat check", "item": "k", "settle": "both", "answers": [True, False], "down": 0,
                     "verdict": False, "split": True},
                    {"agent": "repeat check", "item": "l", "settle": "both", "answers": [], "down": 2, "verdict": None,
                     "split": False}], rows
    assert same_story_both(yes, "", asks) == {} == same_story_both("", yes, asks), "a helper with no line: not answered, it goes up"
    asked = [[["St. Cloud LIVE\nbuslee finds fit at csb"], asks[0][1]]]
    assert news_answers(asked, yes, no) == ({"St. Cloud LIVE\nbuslee finds fit at csb": None}, 1)
    assert news_answers(asked, yes, yes) == ({"St. Cloud LIVE\nbuslee finds fit at csb": asks[0][1][0]}, 1)
    held = plan([item(kind="news", start=None, end=None, category="announcement", title="Buslee finds fit at CSB", source_name="The North Table",
                      source_url="https://www.instagram.com/p/Dx1/")], [], today, INTERESTS, history=[],
                asked={"The North Table\nbuslee finds fit at csb": asks[0][1][0]})
    assert outcome(held, 0) == "repeat" and held["held"][0][1] is asks[0][1][0] \
        and held["held"][0][0]["title"] == "Buslee finds fit at CSB", "plan keeps the question of a News held back, for the report"


def t_closings_wait():
    """A calendar's closing says when it goes up, and each day's is its own (BP app town-feed 50)."""
    ahead = lambda days: (TODAY + timedelta(days)).isoformat()
    city = dict(kind="news", category="announcement", source_name="City of St. Joseph", all_day=True,
                source_url="https://www.stjosephmn.gov/Calendar.aspx", title="Holiday: City Offices Closed")
    closing = lambda days, **more: item(**{**city, "start": ahead(days), "shows_from": ahead(days - 7),
                                           "source_url": f"{city['source_url']}?EID={days}", **more})
    r = plan([closing(20), closing(21), closing(20), item(**{**city, "start": None, "title": "City Offices Closed"})],
             [], TODAY, INTERESTS)
    assert [outcome(r, i) for i in range(4)] == ["news", "news", "repeat", "news"], r["outcomes"]
    held = r["news"][0]
    assert held["shows_from"] == datetime.combine(TODAY + timedelta(13), time()).replace(tzinfo=LOCAL).isoformat(), held
    assert r["news"][2]["shows_from"] is None, "other News goes up as it's written"
    # Another morning: one waiting in the app, read as the database gives it back.
    now = datetime.now(LOCAL)
    stamp = lambda days: (now + timedelta(days)).isoformat()
    waiting = {"title": "Holiday: City Offices Closed", "source_name": "City of St. Joseph", "status": "published",
               "place_entry_id": held["place_entry_id"], "source_url": city["source_url"],
               "created_at": stamp(-60), "published_at": stamp(13), "starts_at": held["starts_at"]}
    assert news_lasts_until(waiting) > now + timedelta(13), "it catches its repeats until it has gone up and left"
    assert news_lasts_until(dict(waiting, posted_at=stamp(-61))) > now + timedelta(13), "held back: its post's time is no matter"
    late = {"created_at": stamp(-1), "published_at": stamp(-1), "posted_at": stamp(-5)}
    assert news_lasts_until(late) < now + timedelta(3), "found late: its week counts from the post, as the Town feed's (town-feed 70)"
    again = lambda **more: outcome(plan([item(**{**city, **more})], [], TODAY, INTERESTS, recent_news=[waiting]), 0)
    assert again(start=ahead(20), shows_from=ahead(13)) == "repeat", "the same day, read again"
    assert again(start=ahead(20)) == "repeat", "the City's post about that day"
    assert again(start=ahead(21), shows_from=ahead(14)) == "news", "the next day's closing"
    assert again(start=None, title="City Offices Closed") == "news", "a snow day it can't swallow"
    assert again(start=ahead(3), title="City Offices Closed") == "news", "a post about another day"
    # Words can't end a closing before its day; an end the calendar gives stands.
    ends = lambda **more: plan([closing(20, **more)], [], TODAY, INTERESTS)["news"][0]["ends_on"]
    assert ends(blurb=f"Sign up by {TODAY + timedelta(5):%b} {(TODAY + timedelta(5)).day}.") is None
    assert ends(end=ahead(23)) == ahead(23)
    assert outcome(plan([closing(20, shows_from="soon")], [], TODAY, INTERESTS), 0) == "skipped", "an unreadable day"


def t_news_state_initials_tell_nothing():
    """Kidstop's "Boys & Girls Clubs get CLA Foundation funding" came back the next morning as "Boys & Girls Clubs of
    Central MN get CLA Foundation funding" (2026-11-05). "MN" is only where; a road's number still tells two apart."""
    def news(source, title):
        return item(kind="news", start=None, category="announcement", source_name=source, title=title,
                    source_url="https://www.bgcmn.org/news/")
    first = {"title": "Boys & Girls Clubs get CLA Foundation funding", "source_name": "Kidstop",
             "place_entry_id": where(None, "Kidstop")}
    road = {"title": "MN 23 westbound: Crash near Saint Cloud", "source_name": "Minnesota 511",
            "place_entry_id": where(None, "Minnesota 511")}
    r = plan([news("Kidstop", "Boys & Girls Clubs of Central MN get CLA Foundation funding"),
              news("Minnesota 511", "MN 15 westbound: Crash near Saint Cloud"),
              news("Minnesota 511", "I-94 westbound: Crash near Saint Cloud")],
             [], TODAY, INTERESTS, recent_news=[first, road])
    assert [outcome(r, i) for i in range(3)] == ["repeat", "news", "news"], r["outcomes"]


def t_one_host_no_place_is_one():
    """The City's catalog has "Youth dodgeball" at Kennedy and its board "Youth volleyball and dodgeball" at the gym;
    its flyer gave each night no place (2026-11-04). One host, the very same start, shared title words: one Event.
    A later start, another host or other words stay apart."""
    def listing(title, clock, location, uid):
        return listed(title=title, event_date="2026-11-12", start_time=clock, location=location,
                      source_name="City of St. Joseph", source_uid=uid)
    dodge = listing("Youth dodgeball", "7 PM", "Kennedy Community School", "rec1:4429103")
    both = listing("Youth volleyball and dodgeball", "6 PM", "Kennedy Community School gym", "board:abc")
    flyer = item(title="Youth Dodgeball", start="2026-11-12T19:00:00-06:00", end=None, place="",
                 source_name="City of St. Joseph", source_url="https://secure.rec1.com/MN/st-joseph-mn/catalog")
    assert run([flyer], [dodge])["events"][0]["id"] == dodge["id"]
    assert run([dict(flyer, title="Youth Volleyball", start="2026-11-12T18:00:00-06:00")], [both])["events"][0]["id"] == both["id"]
    for other in (dict(flyer, start="2026-11-12T20:00:00-06:00"), dict(flyer, source_name="Sal's Bar and Grill"),
                  dict(flyer, title="Adult Dodgeball")):
        assert run([other], [dodge])["events"][0]["id"] is None, other


def t_news_shouted_or_hyphened_is_one():
    """White Peony's boo baskets: one offer posted three times on Oct 26 and 27, as "Build-your-own boo
    basket", "Build-your-own BOO baskets" and "Build Your Own Boo Baskets at White Peony". Capitals and
    hyphens don't make it another News (smooth-mornings 05). Different specials from one place stay apart."""
    def posts(source, titles):  # each its own post, as they were
        return [item(kind="news", start=None, category="business", source_name=source, title=t,
                     source_url="https://www.instagram.com/p/" + re.sub(r"\W", "", t) + "/") for t in titles]
    first = {"title": "Build-your-own boo basket", "source_name": "White Peony Boutique",
             "place_entry_id": where(None, "White Peony Boutique")}
    r = plan(posts("White Peony Boutique", ["Build-your-own BOO baskets", "Build Your Own Boo Baskets at White Peony"]),
             [], TODAY, INTERESTS, recent_news=[first])
    assert [outcome(r, i) for i in range(2)] == ["repeat", "repeat"], r["outcomes"]
    week = [{"title": t, "source_name": "The House Food & Tap", "place_entry_id": where(None, "The House Food & Tap")}
            for t in ("Half-price wings Tuesday", "Two-for-one apps", "Wing NIGHT", "Free cookie Friday", "New winter menu",
                      "BOO Basket")]
    # Weekdays, free and new are filler: "FREE coffee Friday" shares nothing with "Free cookie Friday" that names it.
    titles = ["Half price burgers Thursday", "Two-for-one drinks", "Taco night", "$10 Pour of the Week", "Half-price taps",
              "FREE coffee Friday", "NEW fall menu", "BOO Bash"]
    r = plan(posts("The House Food & Tap", titles), [], TODAY, INTERESTS, recent_news=week)
    assert [outcome(r, i) for i in range(len(titles))] == ["news"] * len(titles), list(zip(titles, r["outcomes"]))


def t_all_day_a_day_apart_is_one():
    """White Peony's site started Bootique Week on Sunday, its Instagram ("Boo-tique") on Monday."""
    peony = dict(start="2026-10-26", end="2026-10-30", all_day=True, place="White Peony Boutique",
                 source_name="White Peony Boutique", interest=None)
    site = listed(title="Bootique Week", event_date="2026-10-25", start_time=None, all_day=True,
                  location="White Peony Boutique", source_name="White Peony Boutique", source_uid="page:a")
    r = run([item(title="Boo-tique Week", source_url="https://instagram.com/p/1", **peony)], [site])
    assert r["events"][0]["id"] == site["id"] and outcome(r, 0) == "merged", r["outcomes"]
    apart = run([item(title="Garage sale", **dict(peony, start="2026-10-26", end=None)),
                 item(title="Garage sale", **dict(peony, start="2026-10-28", end=None, source_name="City"))])
    assert len(apart["events"]) == 2, "two days apart stay two"


def t_no_time_joins_the_timed_one():
    """Milk & Honey's Instagram gave no time; its site said 6:30 PM (2026-10-27)."""
    site = listed(title="Sauna, Yoga, Ice Bath, Cider", event_date="2026-11-12", start_time="6:30 PM",
                  location="Milk & Honey Ciders", source_name="Milk & Honey Ciders", source_uid="page:a")
    post = dict(start="2026-11-12", end=None, all_day=True, source_name="Milk & Honey Ciders", interest=None)
    r = run([item(title="Yoga, Sauna & Cider", place="Milk & Honey Ciders", **post)], [site])
    assert r["events"][0]["id"] == site["id"] and outcome(r, 0) == "merged", r["outcomes"]
    r = run([item(title="Yoga, Sauna & Cider", place="", **post)], [site])
    assert r["events"][0]["id"] == site["id"], "with no place either, it is still the poster's own"
    r = run([item(title="Yoga, Sauna & Cider", place="Milk & Honey Ciders", **dict(post, start="2026-11-13"))], [site])
    assert r["events"][0]["id"] is None, "the next day stays apart"


def t_later_read_fills_the_time():
    """The Instagram post came first with no time; the site's 6:30 PM listing came a day later."""
    post = listed(title="Yoga, Sauna & Cider", event_date="2026-11-12", start_time=None, all_day=True,
                  location="Milk & Honey Ciders", source_name="Milk & Honey Ciders Instagram", source_uid="page:p")
    site = item(title="Sauna, Yoga, Ice Bath, Cider", start="2026-11-12T18:30:00-06:00", end=None,
                place="Milk & Honey Ciders", source_name="Milk & Honey Ciders", interest=None)
    g = run([site], [post])["events"][0]
    assert g["id"] == post["id"] and g["row"]["start_time"] == "6:30 PM" and not g["row"]["all_day"], g["row"]
    assert (g["row"]["source_name"], g["row"]["source_uid"], g["row"]["title"]) == \
        (post["source_name"], "page:p", "Yoga, Sauna & Cider"), "it updates the listed row, not a new one"
    hidden = dict(post, id="22222222-2222-2222-2222-222222222222", status="rejected", title="Yoga Sauna")
    shown = listed(title="Sauna, Yoga, Ice Bath, Cider", event_date="2026-11-12", start_time="6:30 PM",
                   location="Milk & Honey Ciders", source_name="Milk & Honey Ciders", source_uid="page:s")
    again = item(title="Yoga, Sauna & Cider", start="2026-11-12", end=None, all_day=True,
                 place="Milk & Honey Ciders", source_name="Somebody", interest=None)
    assert run([again], [hidden, shown])["events"][0]["id"] == shown["id"], "a shown, timed listing first"


def t_merge_true_pair():
    a = item(source_name="City of St. Joseph", title="Print Making Workshop (native plants)",
             start="2026-11-20T10:00:00-06:00", end=None, place="Saint John's University, 2850 Abbey Plaza, Collegeville",
             town="Collegeville", area="campus", source_uid="2443")
    old = listed(id="22222222-2222-2222-2222-222222222222", title="Print making with native plants",
                 event_date="2026-11-20", start_time="10 AM", location="Outdoor U, Saint John's University",
                 source_uid="board:e74e")
    r = run([a], [old])
    assert len(r["events"]) == 1 and r["events"][0]["id"] == old["id"], r["events"]
    assert outcome(r, 0) == "merged" and "Print making with native plants" in r["outcomes"][0][1]


def t_merge_near_miss_kept_apart():
    work = listed(title="City Council Work Session", event_date="2026-10-19", start_time="5 PM",
                  location="St. Joseph City Hall", source_name="City of St. Joseph", source_uid="2354")
    meeting = item(source_name="Newsleaders", trust="secondhand", title="City Council Meeting",
                   start="2026-10-19T18:00:00-05:00", end=None, place="St. Joseph City Hall", interest=None, size="everyday")
    r = run([meeting], [work])
    assert r["events"][0]["id"] is None and outcome(r, 0) == "published", "work session and meeting are two events"
    other_park = [item(place="Centennial Park shelter"), item(place="Millstream Park shelter", source_name="City")]
    assert len(run(other_park)["events"]) == 2, "two parks are two places"
    later = [item(), item(source_name="City", start="2026-10-24T18:00:00-05:00")]
    assert len(run(later)["events"]) == 2, "two hours apart"
    no_place = [item(), item(source_name="City", place="")]
    assert len(run(no_place)["events"]) == 2, "an unknown place is not the same place"
    game = dict(place="Sartell High School", town="Sartell", area="game", start="2026-10-23T19:00:00-05:00")
    two_sports = [item(title="Sartell vs Tech football", **game), item(title="Sartell vs Tech volleyball", source_name="SRT", **game)]
    assert len(run(two_sports)["events"]) == 2, "football and volleyball are two games"
    levels = [item(title="Sartell vs Tech football", **game),
              item(title="Sartell vs Tech JV football", source_name="SRT", **dict(game, start="2026-10-23T18:00:00-05:00"))]
    assert len(run(levels)["events"]) == 2, "JV and varsity are two games"
    one_source = [item(source_uid="a1"), item(source_uid="a2", title="Plant Bingo night", start="2026-10-24T17:00:00-05:00")]
    assert len(run(one_source)["events"]) == 2, "a source's own two ids at two starts are two events"
    board = listed(title="School Board meeting", event_date="2026-10-21", start_time="6:30 PM",
                   location="Colman Theatre, Benedicta Arts Center", source_name="Kennedy", source_uid="board:532f")
    feed = item(title="School Board Meeting", start="2026-10-21T18:30:00-05:00", place="Colman Theater",
                source_name="Kennedy", source_uid="877641_2026-10-21")
    r2 = run([feed], [board])
    assert r2["events"][0]["id"] == board["id"] and outcome(r2, 0) == "merged", "a board copy is not the source's own id"
    assert any("kept apart" in n and "City Council Work Session" in n for n in r["notes"]), r["notes"]


def t_posted_twice():
    """One listing a source posted twice under two ids is one Event (watch-every-place 14); two
    levels of one game, or a doubleheader, stay two."""
    game = dict(title="SJU Basketball vs St. Cloud State", place="Sexton Arena, Collegeville", source_name="SJU Athletics",
                source_url="https://my.csbsju.edu/public/events/4852614", start="2026-10-29T18:00:00-05:00", end=None,
                area="game", interest="watch_sports", size="everyday")
    old = listed(title=game["title"], event_date="2026-10-29", start_time="6 PM", location=game["place"],
                 source_name="SJU Athletics", source_uid="4168764")
    r = run([item(source_uid="4852614", **game)], [old])
    assert len(r["events"]) == 1 and r["events"][0]["id"] == old["id"] and outcome(r, 0) == "merged", r["outcomes"]
    assert len(run([item(source_uid="4168764", **game), item(source_uid="4852614", **game)])["events"]) == 1, \
        "both new the same morning"
    # The calendar now lists only the new id: the listed row takes its changes, under its own uid.
    twin = dict(old, mentions=[{"source_name": "SJU Athletics", "source_url": game["source_url"], "source_uid": "4852614"}])
    moved = run([item(source_uid="4852614", **dict(game, start="2026-10-29T19:00:00-05:00"))], [twin])["events"][0]
    assert moved["id"] == old["id"] and moved["row"]["start_time"] == "7 PM" and moved["row"]["source_uid"] == "4168764", moved
    night = dict(game, title="SJU Basketball vs Concordia-Moorhead: Senior Night")  # past 40, and still one game
    again = run([item(source_uid="campus:2", **night)], [dict(old, title=night["title"], category="watch_sports")])["events"]
    assert [e["id"] for e in again] == [old["id"]], "a long named game posted again lands on its row"
    at = dict(game, title="", place="Sartell High School Gym, Auxiliary", source_name="Sartell High School")
    levels = [item(source_uid="bound:c", **dict(at, title="Apollo Boys Basketball vs Sartell · C-squad")),
              item(source_uid="bound:c2", **dict(at, title="Apollo Boys Basketball vs Sartell · C2-squad"))]
    assert len(run(levels)["events"]) == 2, "a school's C and C2 games are two"
    later = [item(source_uid="a1", **game), item(source_uid="a2", **dict(game, start="2026-10-29T18:45:00-05:00"))]
    assert len(run(later)["events"]) == 2, "two starts, even 45 minutes apart, are two"
    meet = dict(title="Section 6A Girls Swim Meet", place="St. Cloud Tech High School", source_name="Tech High School",
                all_day=True, end=None, area="game", interest="watch_sports", size="everyday")
    days = [item(source_uid="mshsl:12", start="2026-11-12", **meet), item(source_uid="mshsl:13", start="2026-11-13", **meet)]
    assert len(run(days)["events"]) == 2, "a meet's two days are two"
    # A listed row whose title was fixed by hand: the portal's copy finds it by its id, and SIDEARM's copy of the very
    # same listing joins that copy, not a second card (sourcing-costs 04).
    swim = dict(game, title="SJU Swimming and Diving vs Gustavus Adolphus", place="Warner Palaestra Pool, Collegeville",
                start="2027-01-30T13:00:00-06:00")
    fixed = listed(title="SJU Swim and Dive vs Gustavus", event_date="2027-01-30", start_time="1 PM",
                   location=swim["place"], source_name="SJU Athletics", source_uid="4075151")
    both = run([item(source_uid="4075151", **swim), item(source_uid="sidearm:vcal_9590-gojohnnies.com", **swim)], [fixed])
    assert [e["id"] for e in both["events"]] == [fixed["id"]], both["outcomes"]
    # The campus calendar posted CSB's home hockey again on Dec 2 under new ids, its sport now "#15 Hockey", the poll's
    # ranking (watch-every-place 64): still the listing already listed, a Mention of it, not a second Event.
    hockey = dict(game, title="CSB #15 Hockey vs St. Scholastica", place="Ritsche Arena, St. Cloud",
                  source_name="CSB Athletics", source_url="https://my.csbsju.edu/public/events/5006501",
                  start="2026-12-05T17:00:00-06:00", end="2026-12-05T20:00:00-06:00")
    first = listed(id="57159ca1-70af-4193-8782-fcebdb94a5bf", title="CSB Hockey vs St. Scholastica",
                   event_date="2026-12-05", start_time="5 PM", location=hockey["place"], source_name="CSB Athletics",
                   source_uid="4865626", source_url="https://gobennies.com/calendar.aspx?game_id=10398&sport_id=7",
                   place_entry_id="activities-athletic-csb")
    r = run([item(source_uid="5006501", **hockey)], [first])
    assert [e["id"] for e in r["events"]] == [first["id"]], r["outcomes"]
    assert r["events"][0]["row"]["title"] == first["title"], r["events"][0]["row"]
    # SJU's Dec 5 game vs St. Olaf the same way, on Nov 29.
    olaf = dict(game, title="SJU Basketball vs St. Olaf", source_url="https://my.csbsju.edu/public/events/5006481",
                start="2026-12-05T17:00:00-06:00", end="2026-12-05T19:00:00-06:00")
    sju = listed(id="a061c501-2706-46e0-90ca-89d45ddbe5f3", title=olaf["title"], event_date="2026-12-05",
                 start_time="5 PM", location=olaf["place"], source_name="SJU Athletics", source_uid="4852655",
                 source_url="https://tickets.csbsju.edu/event/sju-basketball-vs-st-olaf-8kekrk", place_entry_id="sju")
    r = run([item(source_uid="5006481", **olaf)], [sju])
    assert [e["id"] for e in r["events"]] == [sju["id"]], r["outcomes"]


def t_same_time_no_place():
    feed = listed(id="33333333-3333-3333-3333-333333333333", title="City Council Meeting", event_date="2026-10-19",
                  start_time="6 PM", location=None, source_name="City of St. Joseph", source_uid="2310")
    page = item(title="City Council Meeting", start="2026-10-19T18:00:00-05:00", end=None, place="",
                source_name="City of St. Joseph", interest=None, size="everyday")
    r = run([page], [feed])
    assert len(r["events"]) == 1 and r["events"][0]["id"] == feed["id"], "the page's copy of a feed meeting is one Event"
    work = dict(page, title="City Council Work Session")
    assert run([work], [feed])["events"][0]["id"] is None, "another title at the same time stays apart"
    park = dict(feed, title="Park Board Meeting")  # a council meeting has City Hall to go on (MEETS_AT)
    later = dict(page, title="Park Board Meeting", start="2026-10-19T18:30:00-05:00")
    assert run([later], [park])["events"][0]["id"] is None, "half an hour later, with no place to go on, stays apart"


def t_no_place_is_its_posters_own():
    """The sisters' calendar names no place; the campus calendar lists the same evening at
    Saint Benedict's Monastery, one of their names. That is one Event (Jesse, 2026-10-21)."""
    campus = listed(title="Anniversary of the Dedication of Sacred Heart Chapel", event_date="2026-10-23",
                    start_time="7 PM", location="Saint Benedict's Monastery",
                    source_name="Saint Benedict's Monastery", source_uid="4770133")
    sisters = item(title="Anniversary of the Dedication of Sacred Heart Chapel", start="2026-10-23T19:00:00-05:00",
                   end=None, place="", source_name="Sisters of the Order of Saint Benedict",
                   source_uid="10000638-1792782000-1792785600@sbm.osb.org", interest=None, size="everyday")
    r = run([sisters], [campus])
    assert len(r["events"]) == 1 and r["events"][0]["id"] == campus["id"], r["events"]
    all_day = run([dict(sisters, start="2026-10-24", all_day=True)],
                  [dict(campus, event_date="2026-10-24", start_time=None, all_day=True)])
    assert all_day["events"][0]["id"] == campus["id"], "both all day, the same day"
    later = dict(sisters, start="2026-10-23T19:30:00-05:00")
    assert run([later], [campus])["events"][0]["id"] is None, "with no place, only the very same start"
    city = dict(sisters, source_name="City of St. Joseph", source_url="https://www.stjosephmn.gov/")
    assert run([city], [campus])["events"][0]["id"] is None, "the City's own place is not the monastery"
    unknown = dict(campus, location="Lakeside Bandshell")
    assert run([sisters], [unknown])["events"][0]["id"] is None, "a place not in the registry tells nothing"


def t_place_is_not_its_title():
    """BP app backlog 66: Sunny Mary Meadow's Dec 22 market re-read with its own name as its place. The stored room
    stays; a new Event is at its poster's; another host's Event named for a Place keeps it. The market is a venue of
    Sunny Mary Meadow, so a vendor's post at it is there."""
    market = item(title="Market at the Meadow", place="The Market at the Meadow", start="2026-12-22T15:00:00-06:00",
                  end=None, source_name="Sunny Mary Meadow", source_url="https://sunnymarymeadow.com/events/")
    old = listed(title="Market at the Meadow", event_date="2026-12-22", start_time="3 PM", location="The Bloom Room",
                 source_name="Sunny Mary Meadow", source_url="https://sunnymarymeadow.com/events/",
                 source_uid="page:2026-12-22T1500:market-meadow")
    r = run([market], [old])
    assert r["events"][0]["id"] == old["id"] and "location" not in payloads(r)["p_events"][0], payloads(r)["p_events"]
    assert any(n.startswith("place is the title") for n in r["notes"]), r["notes"]
    new = run([market])["events"][0]["row"]
    assert (new["location"], new["place_entry_id"]) == (None, "mary-meadow-sunny"), new
    own = run([item(title="Milk & Honey Ciders", place="Milk & Honey Ciders", source_name="City of St. Joseph")])["events"][0]["row"]
    assert (own["location"], own["place_entry_id"]) == ("Milk & Honey Ciders", "milk-and-honey-ciders"), own
    vendor = run([dict(market, title="Tuesday Farmers Market", source_name="Lacey Eide")])["events"][0]["row"]
    assert (vendor["location"], vendor["place_entry_id"]) == ("The Market at the Meadow", "mary-meadow-sunny"), vendor


def t_reread_updates():
    old = listed(title="Fare for All", event_date="2026-12-07", start_time="3:30 PM", location="610 County Rd 2",
                 source_name="City of St. Joseph", source_uid="2336", shows_from="2026-11-23")
    moved = item(source_name="City of St. Joseph", source_uid="2336", title="Fare for All",
                 start="2026-12-14T15:30:00-06:00", end=None, place="610 County Rd 2", size="everyday", interest=None)
    r = run([moved], [old])
    g = r["events"][0]
    assert len(r["events"]) == 1 and g["id"] == old["id"] and g["row"]["source_uid"] == "2336", g
    assert g["row"]["event_date"] == "2026-12-14" and g["row"]["shows_from"] == "2026-11-30", g["row"]
    assert outcome(r, 0) == "merged" and "same source" in r["outcomes"][0][1]
    mine = listed(title="Plant Bingo", event_date="2026-10-24", start_time="4 PM", location="Milk & Honey Ciders",
                  source_name="Milk & Honey Ciders", source_uid="page:2026-10-24T1600:bingo-plant")
    r2 = run([item(title="Plant Bingo for Angel Reins", start="2026-10-24T16:30:00-05:00")], [mine])
    g = r2["events"][0]
    assert g["id"] == mine["id"] and g["row"]["source_uid"] == mine["source_uid"], g
    assert g["row"]["start_time"] == "4:30 PM" and "same source" in r2["outcomes"][0][1], (g["row"], r2["outcomes"])
    # The same page read twice the same morning, no uid: one event.
    assert len(run([item(), item()])["events"]) == 1
    # The plan sends the listed Event's key and what changes; the database writes that as given (codebase-health-3 04).
    sent, = payloads(r)["p_events"]
    assert (sent["source_uid"], sent["event_date"], sent["shows_from"]) == ("2336", "2026-12-14", "2026-11-30") \
        and not {"title", "start_time", "location", "status"} & set(sent), sent


def t_school_only_event_goes_to_its_followers():
    """An Event only a school's own families can go to is its school's, found by the school's name (BP app backlog 81:
    Sartell Middle School's Family Trivia & Game Night, from Sartell High School's Instagram)."""
    teams = known_teams(type("Db", (), {"rest": staticmethod(lambda *_: [
        {"id": "sartell", "name": "Sartell", "short_name": "Sartell", "aliases": [], "school_name": "Sartell High School"}])}))
    notes = []
    row = lambda **kw: event_of(item(start="2027-01-29T18:00:00-06:00", **kw), TODAY, INTERESTS, HOME, notes, teams=teams)[0]["row"]
    own = row(source_name="Sartell High School", followers_only=True)
    assert (own["followers_only"], own["activity_team"]) == (True, "sartell") and not notes, (own, notes)
    assert row(source_name="Sartell High School")["activity_team"] is None, "an open Event names no school"
    assert row(followers_only=True)["activity_team"] is None and "no school to follow" in notes[0], notes


def t_the_clock_is_kept():
    """Chicago's offset from the wrong half of the year changes no clock (BP app watch-every-place 43). The Lions Club's
    page: "6 pm dinner; 6:30 pm meeting", every month."""
    at = lambda start, end=None: (lambda r: (r["start_time"], r["event_date"], r["end_at"]))(
        event_of(item(start=start, end=end), TODAY, INTERESTS, HOME, [])[0]["row"])
    assert at("2027-03-16T18:00:00-06:00") == at("2027-03-16T18:00:00-05:00") == ("6 PM", "2027-03-16", None)
    assert at("2027-01-19T18:00:00-05:00")[0] == "6 PM", "either way round"
    assert at("2027-03-16T23:30:00-06:00")[:2] == ("11:30 PM", "2027-03-16"), "and no other day"
    assert at("2027-04-20T18:00:00-06:00", "2027-04-20T20:00:00-06:00")[2] == "2027-04-20T20:00:00-05:00"
    assert at("2027-03-16T23:00:00+00:00")[0] == "6 PM" and at("2027-03-16T19:00:00-04:00")[0] == "6 PM", "another zone is worked out"


def t_a_wrong_time_stays_right():
    """Bound sends 6 AM for a 6 PM concert every morning (BP app backlog 39); the school's own calendar says 6 to 8 PM."""
    uid = "bound:h2026072607342834381e4ffc66d2545"
    concert = dict(title="SMS Orchestra Concerts", start="2026-12-10T06:00:00-06:00", end=None, place="Sartell Middle School",
                   town="Sartell", area="announced", source_name="Sartell High School", source_uid=uid, interest=None)
    old = listed(title="SMS Orchestra Concerts", event_date="2026-12-10", start_time="6 PM", location="Sartell Middle School, Sartell",
                 source_name="Sartell High School", source_uid=uid, shows_from="2026-11-26")
    was = dict(WRONG_TIMES)
    WRONG_TIMES.clear()
    try:
        read = lambda **kw: (lambda r: (r["events"], r["notes"]))(run([item(**{**concert, **kw})], [old]))
        assert read()[0][0]["row"]["start_time"] == "6 AM", "without the list, Bound's clock is written"
        WRONG_TIMES[(uid, "2026-12-10T06:00")] = {"start": "2026-12-10T18:00:00-06:00", "end": "2026-12-10T20:00:00-06:00"}
        # The exact wrong start, from the school or (one id on every school in it) another's calendar.
        for again in ({}, {"start": "2026-12-10T06:00:00-05:00"}, {"source_name": "Cathedral High School"}):
            events, notes = read(**again)
            g = events[0]
            assert len(events) == 1 and g["id"] == old["id"], (again, events)
            assert (g["row"]["event_date"], g["row"]["start_time"], g["row"]["end_at"]) == (
                "2026-12-10", "6 PM", "2026-12-10T20:00:00-06:00"), (again, g["row"])
            assert any(n.startswith("time kept: 'SMS Orchestra Concerts'") for n in notes), notes
        # A real change lands as sent: another day, another clock, all day, another Event at the same start.
        for kw, want in (({"start": "2026-12-11T19:00:00-06:00"}, ("2026-12-11", "7 PM")),
                         ({"start": "2026-12-11T06:00:00-06:00"}, ("2026-12-11", "6 AM")),
                         ({"start": "2026-12-10T18:30:00-06:00"}, ("2026-12-10", "6:30 PM")),
                         ({"start": "2026-12-10", "all_day": True}, ("2026-12-10", None))):
            row = read(**kw)[0][0]["row"]
            assert (row["event_date"], row["start_time"], row["end_at"]) == (*want, None), (kw, row)
        other = run([item(**{**concert, "source_uid": "bound:other", "title": "SMS Swim Meet"})], [])["events"][0]["row"]
        assert other["start_time"] == "6 AM", other
        assert run([item(**{**concert, "start": "soon"})], [])["outcomes"][0][0] == "skipped", "an unreadable start is still skipped"
        # The second copy merges at the right time: the school's own page lists the concert at 6 PM.
        both = run([item(**concert), item(**{**concert, "source_uid": None, "source_name": "Sartell Music Boosters",
                                            "start": "2026-12-10T18:00:00-06:00"})], [])["events"]
        assert len(both) == 1 and both[0]["row"]["start_time"] == "6 PM", both
    finally:
        WRONG_TIMES.clear()
        WRONG_TIMES.update(was)
    # The list itself: every row names the day it is about, a start that differs, an end after it, and why.
    for t in TOWNS.values():
        for w in t.get("wrong_times") or []:
            sent, start = datetime.fromisoformat(w["sent"]), datetime.fromisoformat(w["start"])
            assert w["sent"] == sent.isoformat(timespec="minutes") and start != sent and w.get("why"), w
            assert not w.get("end") or datetime.fromisoformat(w["end"]) > start, w
            right = WRONG_TIMES[(str(w["id"]), w["sent"])]
            assert right["start"].startswith(w["start"]) and (right["end"] or "")[:16] == (w.get("end") or ""), (w, right)


def t_back_home_is_no_move():
    """A listing read twice from a shared calendar, the second time at the calendar's own church (BP app watch-every-place 45)."""
    church = dict(source_name="Church of Saint Joseph", source_url="https://church-of-st-joseph-470993.churchcenter.com/calendar/event/239707592",
                  title="Advent Reconciliation Service", start="2026-12-12T13:00:00-06:00", end="2026-12-12T14:00:00-06:00",
                  interest=None, area="announced")
    old = listed(title="Advent Reconciliation Service", event_date="2026-12-12", start_time="1 PM",
                 location="St. John the Baptist Church", source_name="Church of Saint Joseph", shows_from="2026-11-14",
                 source_uid="page:2026-12-12T1300:advent-reconciliation-service")
    read = lambda was=old, **kw: run([item(**{**church, **kw})], [was])
    for again in ({"place": "Church of St. Joseph"}, {"place": ""}, {"place": "Church of St. Joseph", "start": "2026-12-12T13:00:00-05:00"}):
        r = read(**again)
        row = r["events"][0]["row"]
        assert (row["location"], row["place_entry_id"]) == ("St. John the Baptist Church", "st-john-baptist-parish"), (again, row)
        assert any("kept at 'St. John the Baptist Church'" in n for n in r["notes"]), r["notes"]
    # What stays a move: another place, another time, a source that has its own ids, and from its own church to another's.
    assert read(place="Millstream Park")["events"][0]["row"]["location"] == "Millstream Park"
    later = read(place="Church of St. Joseph", start="2026-12-12T14:00:00-06:00", end=None)["events"][0]["row"]
    assert later["place_entry_id"] == "church-jospehs-st", later
    own = read({**old, "source_uid": "239707592"}, place="Church of St. Joseph", source_uid="239707592")["events"][0]["row"]
    assert own["place_entry_id"] == "church-jospehs-st", own
    out = read({**old, "location": "Church of St. Joseph"}, place="St. John the Baptist Church")["events"][0]["row"]
    assert out["place_entry_id"] == "st-john-baptist-parish", out
    gone = read({**old, "status": "rejected", "review_reason": "wrong_place"}, place="Church of St. Joseph")["events"][0]
    assert gone["status"] == "pending", "a decline its source changed still goes back to Review"


def t_social_reread_keeps_own_page():
    """The Sisters' Facebook event re-reads Advent Sacred Pause, listed from their own site under the same name and made-up
    id: it keeps the site's page, which signups.py reads for "Registration is filled", and the series' price (data-audit 01)."""
    pause = dict(title="Advent Sacred Pause", start="2026-12-09T11:00:00-06:00", end="2026-12-09T12:00:00-06:00",
                 place="", source_name="Sisters of the Order of Saint Benedict", price="$60", interest=None)
    own = "https://sbm.osb.org/event/advent-sacred-pause-virtual/2026-12-02/"
    old = listed(title="Advent Sacred Pause", event_date="2026-12-09", start_time="11 AM", location="Saint Benedict's Monastery",
                 source_name="Sisters of the Order of Saint Benedict", source_uid="page:2026-12-09T1100:advent-pause-sacred",
                 source_url=own, price="$60 for the series", shows_from="2026-11-11", signups_closed_by="page")
    row = run([item(**pause, source_url="https://www.facebook.com/events/1682937032819695/")], [old])["events"][0]["row"]
    assert (row["source_uid"], row["source_url"], row["price"]) == (old["source_uid"], own, "$60 for the series"), row
    # Its own site's re-read, and a row listed from Facebook in the first place, still write what they read.
    moved = "https://sbm.osb.org/event/advent-sacred-pause-virtual/2026-12-09/"
    assert run([item(**pause, source_url=moved)], [old])["events"][0]["row"]["source_url"] == moved
    social = dict(old, source_url="https://www.facebook.com/events/1/")
    row = run([item(**pause, source_url="https://www.facebook.com/events/2/")], [social])["events"][0]["row"]
    assert (row["source_url"], row["price"]) == ("https://www.facebook.com/events/2/", "$60"), row


def t_places_by_the_names_their_hosts_use():
    """Place lines Events gave on 2026-11-28 that the registry didn't answer to, so each card had no Place (data-audit 01, EV-08)."""
    for line, poster, entry in [("St. Joe Meat Market", "JoeTown WinterWalk Festival", "joseph-market-meat-st"),
                                ("Art & Heritage Place", "JoeTown WinterWalk Festival", "st-benedicts-art-heritage"),
                                ("Rolling Ridge", "Second Sunday Events at Rolling Ridge", "rolling-ridge-wedding-event-center"),
                                ("Golden Hour Wellness", "Golden Hour Wellness", "golden-hour-tanning")]:
        assert place_of(line, poster) == (entry, True), (line, place_of(line, poster))


def t_a_game_has_a_team_from_here():
    """A game goes in only when a school or club we cover plays in it, whichever source lists it (Jesse, 2026-12-29, BP app
    watch-every-place 77). One taken out stays out, a new start on it included; a co-op's game stays."""
    def g(a, b, place="Sartell High School", uid="mshsl:121:x:1", **kw):
        return item(title=f"{a} Girls Basketball vs {b}", place=place, area="game", interest="watch_sports", town="Sartell", end=None,
                    source_name="Sartell High School", source_uid=uid, game={"sport": "Girls Basketball", "teams": [a, b]}, **kw)
    r = run([g("Spring Lake Park", "Duluth East"), g("Dawson-Boyd", "Hope Academy", uid="bound:h1"),
             g("Albany", "Goodhue", uid="mshsl:121:y:1"), g("River Lakes", "Bemidji", uid="bound:h2"),
             item(title="SJU Soccer vs Carleton", place="Haws Field", town="Collegeville", area="campus", source_name="SJU Athletics")])
    assert [o[0] for o in r["outcomes"]] == ["skipped", "skipped", "published", "published", "published"], r["outcomes"]
    assert r["outcomes"][0][1] == f"{FROM_AWAY}Spring Lake Park Girls Basketball vs Duluth East, Oct 24", r["outcomes"][0]
    out = listed(title="Spring Lake Park Girls Basketball vs Duluth East", event_date="2026-10-24", start_time="4 PM", location="Sartell High School",
                 source_name="Sartell High School", source_uid="mshsl:121:x:1", status="rejected", review_reason="other",
                 sport="Girls Basketball", team_ids=["spring-lake-park", "duluth-east"])
    again = run([g("Spring Lake Park", "Duluth East", start="2026-10-24T18:00:00-05:00")], [out])
    assert again["events"] == [] and not again["cancelled"] and not any(payloads(again).values()), "taken out stays out, not back to Review"
    page = Known({"granite-city": "granite-city"})
    page.local = frozenset({"granite-city"})
    local = plan([g("Granite City", "Duluth East")], [], TODAY, INTERESTS, teams=page)
    assert outcome(local, 0) == "published", "a team with a page in the app counts too"


def t_misread_comes_back():
    """Like read_events: a decline for a misread goes back to Review when the source changes it."""
    base = dict(title="Plant Bingo", event_date="2026-10-23", start_time="4 PM", location="Milk & Honey Ciders",
                source_name="Milk & Honey Ciders", source_uid="page:2026-10-24T1600:bingo-plant")
    moved = run([item()], [listed(status="rejected", review_reason="wrong_when", **base)])
    assert moved["events"][0]["status"] == "pending", moved["events"][0]["status"]
    not_event = run([item()], [listed(status="rejected", review_reason="not_event", **base)])
    assert not_event["events"][0]["status"] == "rejected", "not an event stays declined"
    # Kennedy's calendar re-reads its Prep Knowledge Bowl with no place; the double it is stays declined (school-search 09).
    held = {**base, "event_date": "2026-10-24", "location": "Saint John's Prep, Collegeville"}
    no_place = run([item(place="")], [listed(status="rejected", review_reason="other", **held)])
    assert no_place["events"][0]["status"] == "rejected", "a read with no place changes nothing"
    elsewhere = run([item()], [listed(status="rejected", review_reason="other", **held)])
    assert elsewhere["events"][0]["status"] == "pending", "another place is a change"
    assert payloads(moved)["p_events"][0]["status"] == "pending", "the plan sends it; the database holds no copy of the rule"
    assert "location" not in payloads(no_place)["p_events"][0], "and keeps the stored place"


def t_cancelled():
    """A found event its schedule dropped is kept and marked cancelled; back on the schedule, it
    is restored (Jesse, 2026-10-15)."""
    game = dict(title="Sartell Volleyball vs ROCORI", event_date="2026-10-20", start_time="7 PM",
                location="ROCORI High School, Cold Spring", source_name="ROCORI High School",
                source_uid="mshsl:153:rocori|sartell:1")
    line = {"kind": "schedule", "uid_prefix": "mshsl:", "from": "2026-10-14", "through": "2026-11-11",
            "sources": ["ROCORI High School", "Sartell High School"]}
    gone = listed(**game)
    r = run([line], [gone])
    assert [o["id"] for o in r["cancelled"]] == [gone["id"]] and outcome(r, 0) == "schedule", r
    assert payloads(r)["p_cancelled"] == [gone["id"]] and not r["events"], "kept: nothing written but the mark"
    for other in (dict(game, source_uid="2336"), dict(game, source_name="City of St. Joseph"),
                  dict(game, event_date="2026-11-20"), dict(game, found=False),
                  dict(game, cancelled_at="2026-10-15T11:00:00Z"), dict(game, status="rejected")):
        assert not run([line], [listed(**other)])["cancelled"], other
    assert not run([], [gone])["cancelled"], "no schedule line, a school not read: nothing called off"
    # Bound lists a meet on each school entered, under one id, and the reader keeps one school's read a morning: the
    # other school's copy is still listed (data-audit 05: the Dec 4 Defender meets, called off on Nov 30).
    theirs = listed(**dict(game, source_name="Sartell High School"))
    read = item(title="Sartell Volleyball vs ROCORI", start="2026-10-20T19:00:00-05:00", end=None, place="ROCORI High School",
                town="Cold Spring", area="game", source_name="Sartell High School", source_uid=game["source_uid"],
                interest="watch_sports", size="everyday")
    assert not run([read, line], [gone, theirs])["cancelled"], "an id read this morning under another school stays"
    # One meet under two ids, joined by the reader (data-audit 05: Cathedral's "Conference Kick" and Bound's "Granite
    # Ridge", Dec 17): the listed copy stands, and no second card is made.
    kick = item(title="Conference Kick", start="2026-10-20T18:30:00-05:00", end=None, place="ROCORI High School",
                town="Cold Spring", area="game", source_name="ROCORI High School", source_uid="mshsl:k1",
                interest="watch_sports", size="everyday")
    ridge = dict(kick, title="Granite Ridge Dance", source_uid="mshsl:k2", joined=[kick])
    on = listed(**dict(game, title="Conference Kick", start_time="6:30 PM", source_uid="mshsl:k1"))
    r = run([ridge, line], [on])
    assert not r["cancelled"] and [(g["id"], g["row"]["title"]) for g in r["events"]] == [(on["id"], "Conference Kick")], r
    back = listed(**dict(game, cancelled_at="2026-10-15T11:00:00Z"))
    seen = item(title="Sartell Volleyball vs ROCORI", start="2026-10-20T19:00:00-05:00", end=None, place="ROCORI High School",
                town="Cold Spring", area="game", source_name="ROCORI High School", source_uid=game["source_uid"],
                interest="watch_sports", size="everyday")
    r = run([seen, line], [back])
    assert not r["cancelled"] and [o["id"] for o in r["restored"]] == [back["id"]], r
    g = r["events"][0]
    assert g["id"] == back["id"] and g["row"]["title"] == "Sartell Volleyball vs ROCORI", g
    merged = listed(**dict(back, source_name="Sartell High School"))  # back on, under the other school's name
    r = run([seen, line], [merged])
    assert r["events"][0]["id"] == merged["id"] and r["restored"] == [merged], "a cancelled one still merges"
    db = " ".join(writes().read_text().split())
    assert payloads(r)["p_restored"] == [merged["id"]], "a re-read restores it through the restored list"
    assert "set cancelled_at = now() " in db and "set cancelled_at = null " in db, "only the mark changes"
    assert "'Cancelled: ' ||" not in db, "the title stays as written: the app shows the tag (ticket 12)"
    assert not re.search(r"\bdelete\s+from\b", db, re.I), "never deleted"


def t_admin_status_kept():
    same = run([item()])["events"][0]["row"]  # the source re-reads it unchanged
    for st, reason in (("rejected", "wrong_when"), ("approved", None), ("pending", "wrong_place")):
        old = listed(status=st, review_reason=reason, **{k: same[k] for k in (
            "title", "event_date", "start_time", "all_day", "location", "source_name", "source_uid")})
        r = run([item()], [old])
        assert r["events"][0]["status"] == st, (st, r["events"][0]["status"])
        assert "status" not in (payloads(r)["p_events"] or [{}])[0], "the plan never sends approved over an admin's call"


def t_show_from_by_size():
    for size, day in (("everyday", "2026-10-10"), ("notable", "2026-09-26"), ("big", "2026-08-29")):
        r = run([item(size=size)])
        assert r["events"][0]["row"]["shows_from"] == day, (size, r["events"][0]["row"]["shows_from"])
    # Run in August, so these sign-ups are still open.
    r = plan([item(size="notable", signup_by="2026-09-30")], [], date(2026, 8, 1), INTERESTS)
    assert r["events"][0]["row"]["shows_from"] == "2026-08-29", "sized up to big to land a week before sign-up closes"
    r = plan([item(size="notable", signup_by="2026-08-30")], [], date(2026, 8, 1), INTERESTS)
    assert r["events"][0]["row"]["shows_from"] == "2026-08-23", "even big misses it: the deadline minus a week"
    assert r["events"][0]["row"]["signup_by"] == "2026-08-30", "the last day to sign up is kept, for the Event page (51)"
    assert run([item()])["events"][0]["row"]["signup_by"] is None
    r = run([item(size="huge")])
    assert r["events"][0]["row"]["shows_from"] == "2026-10-10" and "size" in " ".join(r["notes"])


def t_kept_out_when_nobody_can_go():
    r = run([item(closed=True)])
    assert [(x["title"], by) for x, by in r["closed"]] == [("Plant Bingo", "listing")], r["closed"]
    assert r["events"][0]["row"]["shows_from"] == "2026-09-26", "its day is its size's; the mark keeps it out"
    assert run([item(signup_by="2026-10-13")])["closed"], "sign-ups closed yesterday"
    r = run([item(signup_by="2026-10-14")])
    assert not r["closed"] and r["events"][0]["row"]["shows_from"] == "2026-09-26", "sign-ups close today: still open"
    assert not run([item()])["closed"] and not run([item(closed=False)])["opened"]
    assert run([item(closed="yes")])["outcomes"][0] == ("skipped", "invalid: closed must be true or false")


def t_listed_event_fills_and_opens():
    """A listed Event whose own source now says closed comes out; its next item that doesn't say so opens it (watch-every-place 49)."""
    old = dict(title="Plant Bingo", event_date="2026-10-24", start_time="4 PM", location="Milk & Honey Ciders",
               source_name="Milk & Honey Ciders", source_uid="page:2026-10-24T1600:bingo-plant", shows_from="2026-10-10")
    r = run([item(closed=True)], [listed(**old)])
    assert [(x["source_uid"], by) for x, by in r["closed"]] == [(old["source_uid"], "listing")] and not r["opened"], r["closed"]
    assert not run([item(closed=True)], [listed(**old, signups_closed_by="listing")])["closed"], "marked once"
    assert not run([item()], [listed(**old, signups_closed_by="listing")])["opened"], "an item that says nothing opens nothing"
    r = run([item(closed=False)], [listed(**old, signups_closed_by="listing")])
    assert [x["source_uid"] for x in r["opened"]] == [old["source_uid"]], "it opened again"
    assert not run([item(closed=False)], [listed(**old, signups_closed_by="page")])["opened"], "only its page opens one its page closed"
    from morning_run import FakeDb
    db = FakeDb()
    lines = mark_signups(run([item(closed=True)], [listed(**old)]), db)
    assert lines == ["- Sign-ups closed, out of the Town feed: 2026-10-24 Plant Bingo (Milk & Honey Ciders)"], lines
    (method, path, body), = db.writes()
    assert method == "PATCH" and path.endswith("&signups_closed_by=is.null") and body == {"signups_closed_by": "listing"}, db.writes()

    def refuse(*a):
        raise DbError("PATCH", "club_events", 403, "permission denied")
    assert mark_signups(r, FakeDb(answers={"club_events": refuse}))[0].startswith("[morning] sign-ups mark failed"), "a line"


def t_its_own_host_takes_it_over():
    """The School of Theology's talk, listed first from the diocese's paper (live rows of 2026-12-30): the School's own
    calendar takes it over, the paper's copy stays its Mention under either of its ids, and nobody else takes one."""
    paper, page = "The Central Minnesota Catholic events", "https://thecentralminnesotacatholic.org/event/magnifica-humanitas/"
    school = "Saint John's School of Theology"
    talk = dict(title="Magnifica Humanitas", start="2026-11-13T09:00:00-06:00", end="2026-11-13T13:00:00-06:00",
                town="Collegeville", area="campus", interest="faith", blurb="Noreen Herzfeld on faith and AI.")
    theirs = item(**talk, place="Emmaus Hall, St John's Rd, Collegeville, MN, USA", source_name=school, source_uid="5007485",
                  source_url="https://my.csbsju.edu/public/events/5007485")
    papers = lambda uid: item(**talk, place="Emmaus Hall", source_name=paper, source_uid=uid, trust="squishy",
                              source_url=f"{page}2026-11-13/")
    said = lambda source, url, uid, trust, sure=True: dict(source_name=source, source_url=url, source_uid=uid, trust=trust, sure=sure)
    first = said(paper, f"{page}2026-11-13/", "10009234-1@paper", "squishy")
    old = dict(title="Magnifica Humanitas", event_date="2026-11-13", start_time="9 AM", end_at="2026-11-13T13:00:00-06:00",
               location="Emmaus Hall", place_entry_id="central-minnesota-catholic-events", source_name=paper,
               source_uid=f"run:{page}", source_url=f"{page}2026-11-13/", shows_from="2026-10-30", mentions=[first])
    r = run([theirs], [listed(**old)])
    assert outcome(r, 0) == "merged" and [(o["source_name"], n["source_name"]) for o, n in r["hosts"]] == [(paper, school)], r["hosts"]
    from morning_run import FakeDb
    db = FakeDb()
    lines = [f"- Its own host now: 2026-11-13 Magnifica Humanitas ({school}, was {paper})"]
    assert take_over(r, db, dry_run=True) == lines and not db.writes(), "a dry run writes nothing"
    assert take_over(r, db) == lines, "one line for the report"
    (method, path, body), = db.writes()
    assert method == "PATCH" and path.startswith("club_events?id=eq.11111111") and body == {
        "source_name": school, "source_uid": "5007485", "source_url": "https://my.csbsju.edu/public/events/5007485"}, db.writes()

    def refuse(*a):
        raise DbError("PATCH", "club_events", 409, "duplicate key")
    assert take_over(r, FakeDb(answers={"club_events": refuse}))[0].startswith("[hosts] Magnifica Humanitas stays under"), "a line"
    # The next mornings: the row is the School's own, and the paper's copy joins it under the id it gives that day.
    mine = said(school, body["source_url"], "5007485", "official")
    now = listed(**{**old, **body, "mentions": [first, mine]})
    for uid in ("10009234-1@paper", f"run:{page}"):
        r = run([theirs, papers(uid)], [now])
        assert len(r["events"]) == 1 and [outcome(r, i) for i in (0, 1)] == ["merged"] * 2 and not r["hosts"], (uid, r["outcomes"])
        assert r["events"][0]["change"]["place_entry_id"] == "sju", r["events"][0]["change"]
    # Nobody else's listing takes one: a calendar at someone else's place, an unsure read, a Facebook event, a paper; and
    # an Event under an official source, taken out or a neighbour's own stays as it is.
    took = lambda read, **kw: run([read], [listed(**{**old, **kw})])["hosts"]
    assert took(theirs) and took(theirs, status="pending"), "the control, and one still waiting for its check"
    assert took(theirs, source_name=school, judge_was={"source_name": paper}), "one the check already put under the School: its id and link too"
    assert not took(theirs, source_name="Recreo", judge_was={"source_name": paper}), "one set by hand stays"
    assert not took(dict(theirs, source_name="City of St. Joseph")), "the City only lists it"
    assert not took(dict(theirs, sure=False)) and not took(dict(theirs, trust="squishy"))
    assert not took(dict(theirs, source_uid=None, source_url="https://www.facebook.com/events/1086138507163713/"))
    assert not took(theirs, mentions=[dict(first, trust="official")]) and not took(theirs, mentions=[]), "only over a squishy listing"
    assert not took(theirs, status="rejected") and not took(theirs, found=False) and not took(theirs, cancelled_at="2026-10-01T00:00:00Z")


def t_left_the_catalog():
    """A program gone from its host's list, as the City's go once their sign-ups are over: out (watch-every-place 49)."""
    here = {"kind": "catalog", "uid_prefix": "rec1:", "source_name": "City of St. Joseph", "uids": ["rec1:1", "rec1:2"]}
    on = lambda n, **kw: listed(**{"id": f"{n}" * 8, "title": f"Class {n}", "source_name": "City of St. Joseph",
                                   "source_uid": f"rec1:{n}", **kw})
    rows = [on(1), on(3), on(4, signups_closed_by="catalog"), on(5, status="rejected"), on(6, event_date="2026-10-13"),
            on(7, source_name="City of Sartell"), on(8, source_uid="page:8")]
    out = lambda cat: [x["source_uid"] for x, by in run([cat], rows)["closed"]]
    assert out(here) == ["rec1:3"], out(here)
    assert out({**here, "uids": []}) == [], "a list that read empty closes nothing"
    # The City's calendar lists the program too: that copy neither keeps it in nor opens it.
    copy = item(title="Class 3", source_name="City of St. Joseph", source_uid="2447", start="2026-12-04T19:00:00-06:00", end=None,
                place="Saint John's University", closed=False)
    r = run([here, copy], [on(3)])
    assert [x["source_uid"] for x, by in r["closed"]] == ["rec1:3"] and not r["opened"], (r["closed"], r["outcomes"])
    assert not run([here, copy], [on(3, signups_closed_by="catalog")])["opened"]
    back = item(title="Class 1", source_name="City of St. Joseph", source_uid="rec1:1", start="2026-12-04T19:00:00-06:00", end=None, closed=False)
    assert [x["source_uid"] for x in run([here, back], [on(1, signups_closed_by="catalog")])["opened"]] == ["rec1:1"], "on the list again"
    r = run([here], rows)
    assert outcome(r, 0) == "catalog" and not r["cancelled"], "out of the feed, never called off"


def t_interest_checked():
    r = run([item(interest="live_music"), item(interest="music_arts", title="Stitch and Sip", start="2026-10-28T18:00:00-05:00")])
    rows = [g["row"] for g in r["events"]]
    assert rows[0]["category"] == "live_music" and rows[1]["category"] is None, rows
    assert any("music_arts" in n for n in r["notes"]), r["notes"]


def t_place_entry():
    arena = item(title="SJU Hockey vs Augsburg", place="Sexton Arena", town="Collegeville", area="campus",
                 source_name="SJU Athletics", interest="watch_sports")
    shelter = item(title="Picnic in the Park", place="Centennial Park shelter", source_name="City of St. Joseph",
                   source_url="https://www.stjosephmn.gov/")
    zoo = item(title="Family Zoo Day", place="Hemker Park & Zoo", town="Freeport", area="announced",
               source_name="City of St. Joseph", source_url="https://www.stjosephmn.gov/")
    band = item(title="Band in the Park", place="Lakeside Bandshell", source_name="City of St. Joseph",
                source_url="https://www.stjosephmn.gov/", start="2026-10-25T18:00:00-05:00")
    r = run([item(), arena, shelter, zoo, band])
    ids = {g["row"]["title"]: g["row"]["place_entry_id"] for g in r["events"]}
    assert ids == {"Plant Bingo": "milk-and-honey-ciders", "SJU Hockey vs Augsburg": "sju",
                   "Picnic in the Park": "centennial-park", "Family Zoo Day": "hemker-park-zoo",
                   "Band in the Park": "city-of-st-joseph"}, ids
    assert [n for n in r["notes"] if "not in the registry" in n] == [
        "place not in the registry: 'Lakeside Bandshell' (City of St. Joseph's picture stands in)"], r["notes"]
    assert "place_entry_id = coalesce(excluded.place_entry_id" in writes().read_text(), "the database keeps it"
    # A namesake in another town is not the home town's Place (nothing-scheduled 07): Waite Park has its own St. Joseph parish.
    parish = dict(item(title="Breakfast", place="St. Joseph Parish", source_name="Knights of Columbus"), area="announced")
    r = run([parish, dict(parish, town="Waite Park", start="2026-10-25T09:00:00-05:00"),
             dict(parish, place="St. Joseph Parish, Waite Park", start="2026-10-26T09:00:00-05:00")])
    ids = [(g["row"]["location"], g["row"]["place_entry_id"]) for g in r["events"]]
    assert ids == [("St. Joseph Parish", "church-jospehs-st"), ("St. Joseph Parish, Waite Park", None),
                   ("St. Joseph Parish, Waite Park", None)], ids


def t_area():
    campus = item(title="Animal Tracking", start="2027-01-09T13:00:00-06:00", place="Saint John's Abbey Arboretum",
                  town="Collegeville", area="campus", source_name="City of St. Joseph")
    game = item(title="Cathedral vs Sartell football", start="2026-10-23T19:00:00-05:00", place="Cathedral High School",
                town="St. Cloud", area="game", source_name="Sartell-St. Stephen Schools", interest="watch_sports")
    away = item(title="Waite Park fair", area="outside", town="Waite Park")
    zoo = item(title="Family Zoo Day", start="2026-10-17T10:00:00-05:00", place="Hemker Park & Zoo",
               town="Freeport", area="announced", source_name="City of St. Joseph")
    r = run([campus, game, away, zoo])
    locs = [g["row"]["location"] for g in r["events"]]
    assert locs == ["Saint John's Abbey Arboretum, Collegeville", "Cathedral High School, St. Cloud",
                    "Hemker Park & Zoo, Freeport"], locs
    named = run([dict(game, place="Sartell High School", town="Sartell")])
    assert named["events"][0]["row"]["location"] == "Sartell High School", "already names its town"
    assert outcome(r, 2) == "skipped" and "outside" in r["outcomes"][2][1]
    r = run([item(town="St. Cloud"), item(place="Cool Spot, 101 Division St, St. Cloud, MN 56301")])
    assert [o[0] for o in r["outcomes"]] == ["skipped", "skipped"], r["outcomes"]
    bare = run([item(place="St. Joseph, MN 56374")])
    assert bare["events"][0]["row"]["location"] is None, "a place naming only the town is no place"
    # The Stearns History Museum (St. Cloud, `home_only`) counts only at St. Joseph's places (data-audit 04).
    museum = dict(source_name="Stearns History Museum", town="St. Cloud", area="announced")
    r = run([item(title="History Heist Escape Room", place="Stearns History Museum", **museum),
             item(title="Gingerbread Architecture", place="Great River Children's Museum", **museum),
             item(title="Hops and History", place="Bad Habit Brewing", **museum),
             item(title="Gingerbread Architecture", place="Church of Saint Joseph", **dict(museum, town="St. Joseph", area="town")),
             item(title="Family Zoo Day", place="Hemker Park & Zoo", town="Freeport", area="announced",
                  source_name="Holistic Flower Farm")])
    assert [o[0] for o in r["outcomes"]][:2] == ["skipped", "skipped"] and "counts only" in r["outcomes"][0][1], r["outcomes"]
    assert [g["row"]["title"] for g in r["events"]] == ["Hops and History", "Gingerbread Architecture", "Family Zoo Day"], \
        [g["row"]["title"] for g in r["events"]]
    # The judge gave Bad Habit Brewing the museum's town: the card says St. Joseph's Bad Habit, not "…, St. Cloud".
    hops = r["events"][0]["row"]
    assert (hops["location"], hops["place_entry_id"]) == ("Bad Habit Brewing", "bad-habit-brewing"), hops


def t_past_and_invalid_skipped():
    bad = [item(start="2026-10-13T19:00:00-05:00"), item(trust="maybe"), item(start="next Friday"),
           item(end="2026-10-24T18:30:00"), item(area=["town"]), item(place=7), "not an object",
           item(kind="news", start="next Friday"), item(size=["big"]), item(title="Time TBA"), item(title="TBD")]
    r = run(bad + [item(), item(title="Trivia: Theme TBA")])
    assert [o[0] for o in r["outcomes"]] == ["skipped"] * len(bad) + ["published"] * 2, r["outcomes"]
    news = run([item(kind="news", title="No school", start="2026-10-15")])["news"][0]
    assert news["starts_at"] == "2026-10-15T00:00:00-05:00", news


def t_newsroom_marked_from_the_registry():
    """A Newsroom's News carries newsroom: true onto its row, by its name or an aka; a shop's carries false (post-card 02)."""
    rows = {n: run([item(kind="news", title="Road work", source_name=n, source_url="https://www.facebook.com/p/1/")])["news"][0]
            for n in ("City of St. Joseph", "Newsleaders", "Milk & Honey Ciders")}
    assert {n: r["newsroom"] for n, r in rows.items()} == {"City of St. Joseph": True, "Newsleaders": True,
                                                            "Milk & Honey Ciders": False}, rows


def t_area_news():
    """An outlet's item goes by its town (BP app area-news 02): the Town's own and a campus story are News as any
    other; a town within the miles, or an area that holds the Town, is Area news, written unseen with its town; past
    the miles, and an outlet's Event elsewhere, are skipped. Nobody else can write Area news."""
    story = lambda **kw: item(**{**dict(kind="news", start=None, category="announcement", source_name="WJON",
                                        trust="secondhand", interest=None, place=""), **kw})
    r = run([story(title="Tax levy up 9.9 percent", source_url="https://wjon.com/levy/"),
             story(title="Costco opens Friday", town="St. Cloud", area="area", source_url="https://wjon.com/costco/"),
             story(title="Johnnies win title", town="Collegeville", area="campus", source_url="https://wjon.com/sju/"),
             story(title="County fair dates set", town="the Stearns County", area="announced", source_url="https://wjon.com/fair/"),
             story(title="Storm closes I-94", town="Central MN", area="area", source_url="https://wjon.com/storm/"),
             story(title="New mall in Monticello", town="Monticello", area="area", source_url="https://wjon.com/mall/"),
             story(title="Rochester plant shuts", town="Rochester", area="outside", source_url="https://wjon.com/plant/"),
             item(title="Sartell SummerFest", town="Sartell", area="announced", place="Pinecone Park", source_name="WJON",
                  trust="secondhand", source_url="https://wjon.com/fest/"),
             item(title="Joetown Rocks", source_name="WJON", trust="secondhand", place="Church of Saint Joseph",
                  source_url="https://wjon.com/rocks/"),
             item(kind="news", title="Sale in Sartell", start=None, town="Sartell", area="area", category="business")])
    assert [outcome(r, i) for i in range(10)] == ["news"] * 5 + ["skipped"] * 3 + ["published", "skipped"], r["outcomes"]
    rows = {n["title"]: (n["status"], n.get("town")) for n in r["news"]}
    assert rows == {"Tax levy up 9.9 percent": ("published", None), "Costco opens Friday": ("staging", "St. Cloud"),
                    "Johnnies win title": ("published", None), "County fair dates set": ("staging", "Stearns County"),
                    "Storm closes I-94": ("staging", "Central Minnesota")}, rows
    assert "Monticello is not within 25 miles" in r["outcomes"][5][1] and "Events come from the places" in r["outcomes"][7][1] \
        and "no news outlet" in r["outcomes"][9][1] and "Area news (St. Cloud)" in r["outcomes"][1][1], r["outcomes"]
    assert all(n["newsroom"] for n in r["news"]), "an outlet is a Newsroom"
    # Local politics (friends 34) goes on Community alone, the Town's own too; only an outlet's story can say so.
    r = run([story(title="Two file for St. Joseph mayor", politics=True, source_url="https://wjon.com/mayor/"),
             story(title="Sartell school levy on the ballot", town="Sartell", area="area", politics=True, source_url="https://wjon.com/vote/"),
             item(kind="news", title="Vote for our pie", start=None, category="business", politics=True)])
    assert [(n["status"], n.get("town")) for n in r["news"]] == [("community", None), ("community", "Sartell"), ("published", None)], r["news"]
    assert r["outcomes"][0][1] == "local politics: on Community only", r["outcomes"]
    # One story from several outlets is one News: the free outlet's, though the paper's came first in the read.
    paper = story(title="Data center pause passes", town="St. Cloud", area="area", source_name="St. Cloud LIVE",
                  source_url="https://www.stcloudlive.com/news/local/pause")
    radio = story(title="Council OKs data center pause", town="St. Cloud", area="area", source_url="https://wjon.com/pause/")
    asks = plan([paper, radio], [], TODAY, INTERESTS, history=[])["ask"]
    assert [(n["source_name"], [c["source_name"] for c in cands]) for n, cands in asks] == [("St. Cloud LIVE", ["WJON"])], asks
    assert f"  1. News written {TODAY:%b} {TODAY.day}: Council OKs data center pause. Plant bingo for Angel Reins Stable, $30, from WJON." \
        in repeat_questions(asks, TODAY), repeat_questions(asks, TODAY)
    key = repeat_key({**asks[0][0]})
    r = plan([paper, radio], [], TODAY, INTERESTS, history=[], asked={key: asks[0][1][0]})
    assert [outcome(r, 0), outcome(r, 1)] == ["repeat", "news"] and [n["source_name"] for n in r["news"]] == ["WJON"], r["outcomes"]
    # A shop's News is asked beside a Newsroom's that shares two title words with it (news 06), an outlet's beside one that shares one.
    shop = item(kind="news", title="Data center pause sale", start=None, category="business")
    other = story(title="Sartell bridge reopens", town="Sartell", area="area", source_name="KNSI",
                  source_url="https://knsiradio.com/bridge/")
    asks = plan([radio, shop, other], [], TODAY, INTERESTS, history=[])["ask"]
    assert [(n["title"], [c["title"] for c in cs]) for n, cs in asks] == [(shop["title"], [radio["title"]])], asks
    # A story left under the bar keeps its link known, so the same link read again is its repeat.
    held = {"title": "Council OKs data center pause", "source_name": "WJON", "place_entry_id": "wjon", "status": "staging",
            "source_url": "https://wjon.com/pause/", "created_at": f"{TODAY - timedelta(3)}T06:30:00-06:00", "gone": True}
    r = plan([dict(radio, title="St. Cloud pauses data centers")], [], TODAY, INTERESTS, recent_news=[held])
    assert outcome(r, 0) == "repeat", r["outcomes"]


def t_game_story_teams():
    """An outlet's game story that names a team with a page goes up at once with its teams, at home or in the area; one
    naming only teams with no page, and any other story, goes as before (BP app area-news 05)."""
    teams = Known({"sartell": "sartell", "tech": "tech", "kennedy": "kennedy", "willmar": "willmar"})
    teams.local = frozenset({"sartell", "tech", "kennedy"})
    story = lambda **kw: item(**{**dict(kind="news", start=None, category="school", source_name="WJON",
                                        trust="secondhand", interest=None, place="", area="area", town="Sartell"), **kw})
    r = plan([story(title="Sartell tops Tech in OT", teams=["Sartell", "Tech"], source_url="https://wjon.com/a/"),
              story(title="Kennedy wins the meet", teams=["Kennedy"], town="St. Joseph", area="town", source_url="https://wjon.com/b/"),
              story(title="Willmar beats Sartell", teams=["Willmar", "Sartell High School"], source_url="https://wjon.com/c/"),
              story(title="Willmar wins at home", teams=["Willmar"], source_url="https://wjon.com/d/"),
              story(title="Sartell bridge reopens", source_url="https://wjon.com/e/")], [], TODAY, INTERESTS, teams=teams)
    rows = {n["title"]: (n["status"], n.get("team_ids")) for n in r["news"]}
    assert rows == {"Sartell tops Tech in OT": ("published", ["sartell", "tech"]),
                    "Kennedy wins the meet": ("published", ["kennedy"]),
                    "Willmar beats Sartell": ("published", ["sartell"]),
                    # Empty, not missing: importance.py keeps it off Community under the bar (friends 34).
                    "Willmar wins at home": ("staging", []), "Sartell bridge reopens": ("staging", None)}, rows
    assert r["outcomes"][0][1] == "game story: sartell, tech's followers", r["outcomes"]
    # Not an outlet: a page's own News keeps no teams.
    r = plan([item(kind="news", title="Sartell tops Tech", start=None, category="school", teams=["Sartell"])], [], TODAY,
             INTERESTS, teams=teams)
    assert "team_ids" not in r["news"][0], r["news"]


def t_one_news_one_link():
    """One News is one link (smooth-mornings 05): a post's address or a feed item's link is its own, so
    repeat_of takes it again from the same source as a repeat. A home page, or a page the registry
    or the social watch reads, is shared by every News read from it, so it keeps the title rule alone."""
    own = [own_link(u) for u in ("https://www.instagram.com/p/DeBoo/",
                                 "https://thenewsleaders.com/where-do-i-vote-on-election-day-nov-3/",
                                 "https://www.facebook.com/permalink.php?story_fbid=pfbid0u6&id=6156",
                                 "https://www.stearnscountymn.gov/", "http://www.2ndavecuts.com",
                                 "https://kennedy.isd742.org/calendar?cal_date=2026-11-01",
                                 "https://www.facebook.com/BoDiddleysDeli/")]
    assert own == [True, True, True, False, False, False, False], own
    # Saved and compared clean: no tracking, m. as www.; Facebook's m. site of a page is still a page.
    assert clean_link("https://www.instagram.com/p/DeBoo/?igsh=MW1&img_index=2") == "https://www.instagram.com/p/DeBoo/"
    assert clean_link("https://m.facebook.com/story.php?story_fbid=1&id=2&utm_source=ig") == \
        "https://www.facebook.com/story.php?story_fbid=1&id=2"
    assert not own_link("https://m.facebook.com/BoDiddleysDeli")
    assert same_link("https://www.instagram.com/p/DeBoo", "https://m.instagram.com/p/DeBoo/?igsh=MW1")
    r = run([item(kind="news", title="Boo baskets", start=None, source_url="https://m.instagram.com/p/DeBoo/?igsh=MW1")])
    assert [n["source_url"] for n in payloads(r)["p_news"]] == ["https://www.instagram.com/p/DeBoo/"]


def t_news_same_link_this_week():
    """The plan decides the link rule (codebase-health-2 04; it was apply_judged's): The North Table's brunch post,
    written again under another title, is a repeat while a published News of the last 7 days has it, from any source.
    Older than 7 days or archived, it is not, unless news_in_db marks it gone (t_post_link_known_after_its_week). The same title under another link is
    a repeat by title, and an item with no link of its own (a home page) keeps the title rule alone."""
    post, home = "https://www.instagram.com/p/De3AnqRDaIV/", "https://www.thenorthtable.com/"
    table = dict(kind="news", start=None, category="business", source_name="The North Table", source_url=post)

    def live(url=post, days=2, status="published", source="The North Table"):
        return {"title": "Sunday brunch is back", "source_name": source, "place_entry_id": where(None, source),
                "source_url": url, "status": status, "created_at": (datetime.now(LOCAL) - timedelta(days)).isoformat()}

    def outcome_of(title, old, url=post):
        r = plan([item(title=title, **dict(table, source_url=url))], [], TODAY, INTERESTS, recent_news=[old])
        return r["outcomes"][0][0]

    reworded = "Bottomless mimosas with brunch"
    assert outcome_of(reworded, live()) == "repeat"
    assert outcome_of(reworded, live(), "https://m.instagram.com/p/De3AnqRDaIV?igsh=MW1") == "repeat", "one link shared two ways"
    assert outcome_of(reworded, live(days=8)) == "news", "older than the Town feed's week"
    assert outcome_of(reworded, live(status="archived")) == "news"
    assert outcome_of(reworded, live(source="Newsleaders")) == "repeat", "one post is one News whoever posts it (data-audit 02)"
    assert outcome_of("Sunday brunch is back", live(), "https://www.instagram.com/p/DfOther/") == "repeat", "by title"
    assert outcome_of(reworded, live(url=home), home) == "news", "a home page is no link of its own"
    assert outcome_of("Sunday brunch is back", live(url=home), home) == "repeat", "the title rule still holds"


def t_post_link_known_after_its_week():
    """Kennedy's measles notice went up Nov 12 and came back Nov 27 under a new short title, once its week was over; the
    same Instagram post was CSB's and CSB Athletics' News a day apart (BP app data-audit 02, NW-05). news_in_db gives the
    News gone from the feed in the last LINK_DAYS, marked gone, for the link rule alone."""
    post = ("https://kennedy.isd742.org/kennedy-news/kennedy-news-stories/~board/742-news-st-cloud-area-school-district-742-516"
            "/post/important-notice-for-district-742-families-measles-activity-and-immunization-records")
    made = lambda days: (datetime.now(LOCAL) - timedelta(days)).isoformat()
    first = {"title": "Measles Notice, District 742", "source_name": "Kennedy Community School", "place_entry_id": None,
             "source_url": post, "status": "published", "created_at": made(15), "published_at": made(15)}
    other = dict(first, source_url=post.replace("measles", "flu"), title="Flu Notice, District 742")
    page = dict(first, source_url="https://wanderingcowmn.com/ice-cream-advent-calendar/", title="Ice Cream Advent Calendar")
    asked = []

    class Db:
        def rest(self, method, path, body=None, prefer=None):
            asked.append(path)
            return [] if "status=eq.published" in path else [first, other, page]
    known = news_in_db(db=Db())
    assert [r["title"] for r in known if r["gone"]] == [first["title"], other["title"]] and "created_at=gte." in asked[1], \
        ("a site's page is no post: its next News is another", known, asked)
    again = dict(kind="news", start=None, category="school", source_name="Kennedy Community School")
    r = plan([item(title="District 742 Measles Notice", source_url=post, **again),
              item(title="District 742 Board Meeting", source_url=post.replace("measles", "board"), **again),
              item(title="Flu Notice, District 742", source_url=post.replace("measles", "vote"), **again)],
             [], TODAY, INTERESTS, recent_news=known)
    assert [outcome(r, i) for i in range(3)] == ["repeat", "news", "news"], \
        ("the same post 15 days on is a repeat; another post isn't, nor one only titled alike once gone", r["outcomes"])


def t_one_post_is_one_news():
    """Well & Company's one post was three News on Oct 23. The second and third fold into the first,
    whose blurb names them, and the report names each one folded. A link shared two ways (a trailing
    slash, m.) is one post; a home page several News share is no post of its own, so they stay."""
    well = dict(kind="news", start=None, category="business", source_name="Well & Company",
                source_url="https://www.instagram.com/p/DeujfJRqwLr/", blurb="Molly joins the team.")
    stearns = dict(well, source_name="Stearns County", source_url="https://www.stearnscountymn.gov/", blurb=None)
    r = run([item(title="Molly now at Well & Company in St. Joe", **well),
             item(title="Microneedling $275 at Well & Company", **dict(well, source_url="https://m.instagram.com/p/DeujfJRqwLr")),
             item(title="Wrinkle-Free Wednesdays", **well),
             item(title="Early Voting", **stearns), item(title="County Road 134 closed", **stearns)])
    assert [outcome(r, i) for i in range(5)] == ["news", "folded", "folded", "news", "news"], r["outcomes"]
    assert r["news"][0]["blurb"] == "Molly joins the team. Also: Microneedling $275 at Well & Company; Wrinkle-Free Wednesdays."
    assert "'Wrinkle-Free Wednesdays' into 'Molly now at Well & Company in St. Joe'" in r["outcomes"][2][1]


def t_news_look_back_is_the_feeds_week():
    """Both rules look back over as long as the Town feed can show a News (smooth-mornings 05, town-feed 49),
    counted from Chicago's now rather than a midnight, and the link rule needs each one's link. A story with no date
    counts for its 7 days, not 6, and one with a date until that date."""
    now = datetime(2026, 10, 29, 21, 40, 12, 5, tzinfo=LOCAL)
    made = lambda days: (now - timedelta(days)).isoformat()
    rows = [{"title": "Plain, 6 days", "created_at": made(6)}, {"title": "Plain, 8 days", "created_at": made(8)},
            {"title": "Ends in 3 days, 20 old", "created_at": made(20), "ends_on": "2026-11-01"},
            {"title": "Ended, 20 old", "created_at": made(20), "ends_on": "2026-10-20"},
            {"title": "About a day ahead, 10 old", "created_at": made(10), "starts_at": "2026-11-16T00:00:00-06:00"},
            {"title": "An ad true on any day, 20 old", "created_at": made(20), "category": "business", "importance": 1},
            {"title": "Ends far off, 31 old", "created_at": made(31), "ends_on": "2027-04-30"}]
    global Supabase
    asked, saved = [], Supabase
    Supabase = lambda: type("Db", (), {"rest": lambda self, method, path: asked.append(path) or rows})()
    try:
        kept = [r["title"] for r in news_in_db(now)]
    finally:
        Supabase = saved
    assert asked[0].endswith("&published_at=gte.2026-09-29T21:40:12-05:00"), asked
    assert "select=title,source_name,place_entry_id,source_url,status,created_at,published_at,posted_at,starts_at,ends_on,category,importance,team_ids&" in asked[0], asked
    assert kept == ["Plain, 6 days", "Ends in 3 days, 20 old", "About a day ahead, 10 old", "An ad true on any day, 20 old"], kept


def t_news_says_when_it_ends():
    """A News keeps the last day it is true, so the Town feed shows it until then (Jesse, 2026-11-06; town-feed 49).
    The phrases are live stories' own, and so are the ones that give no date."""
    today = date(2026, 11, 6)
    end = lambda blurb, **more: news_end({"title": "A story", "blurb": blurb, **more}, today)
    for blurb, want in (("Open Fri-Sun 11-5 through Nov 29 with Haralson.", "2026-11-29"),
                        ("Through Nov. 16: $1.79 egg rolls", "2026-11-16"),
                        ("Offer through November 30.", "2026-11-30"),
                        ("Through November 22, bring a food item", "2026-11-22"),
                        ("Drop off food before November 23", "2026-11-22"),
                        ("Tickets $35 until December 31st", "2026-12-31"),
                        ("through Saturday, Nov. 7", "2026-11-07"),
                        ("through 11/29", "2026-11-29"),
                        ("Sunny Mary Meadow Nov 3 to Dec 22", "2026-12-22"),
                        ("From Oct 1 to Apr 30 members", "2027-04-30"),
                        ("Pass runs through March 31", "2027-03-31"),
                        ("through Jan 5, 2028", "2028-01-05"),
                        ("All November: Birthday Menu", "2026-11-30"),
                        ("all of December", "2026-12-31"),
                        ("through October, the rest of the deal", "2026-10-31"),
                        ("$50 off through the end of the year.", "2026-12-31"),
                        ("on sale all month", "2026-11-30"),
                        # The days a post lists (data-audit 02, NW-01).
                        ("No School on Thursday-Friday, November 26-27", "2026-11-27"),
                        ("Closed Nov. 26-27 and 29; open Saturday 9AM-1PM", "2026-11-29"),
                        ("Closed Nov. 26 and 29; Nov. 27 9 to 2; Nov. 28 9 to noon.", "2026-11-29"),
                        ("Walk-ins welcome Nov. 19, 21, 22 and 24", "2026-11-24")):
        assert str(end(blurb)) == want, (blurb, end(blurb))
    for blurb in ("All 30 taps are half off Tuesday through Thursday, 7pm to close.",
                  "every preschool through fifth-grade student", "on until the season ends", "this Halloween weekend",
                  "all may come", "book through the link in stories", "Rotate through the case.",
                  "through Nov 45", "Doors at 6, Dec 5, 2026", "Dec 5 and 6 pm shows",
                  "SJU football wins MIAC title; NCAA playoff field announced today at 4 p.m.", None):
        assert end(blurb) is None, (blurb, end(blurb))
    assert str(end("through Oct 31")) == "2026-10-31", "over already: the nearest one, not next year's"
    assert str(end("through Nov 29", end="2026-12-01")) == "2026-12-01", "the judge's end wins"
    assert str(end("through Nov 29", end="soon")) == "2026-11-29", "an end that can't be read leaves the words"
    # A card that would read wrong the next day leaves that day (BP app news 06): each a live story's own words.
    posted = dict(posted="2026-12-23T21:00:00+00:00")
    for blurb, want in (("Kidstop at Oak Ridge open 8-5 today.", "2026-12-23"), ("Open until 9 PM tonight.", "2026-12-23"),
                        ("Closed tomorrow for the storm.", "2026-12-24"), ("Shop this weekend to win.", "2026-12-27"),
                        ("Donuts at the bakery Sunday, Dec 27", "2026-12-27")):
        assert str(end(blurb, **posted)) == want, (blurb, end(blurb, **posted))
    assert str(end("Hundreds of crashes", category="road", **posted)) == "2026-12-25", "a road News with no day has 2"
    for blurb, more in (("New hours start today", {}), ("Sign up today.", {}), ("Closed for break after Dec 23", {}),
                        ("Closed for good Dec 7.", {}), ("The council could vote Jan 14", {}), ("A sale today", {"start": "2026-12-24"})):
        assert end(blurb, **posted, **more) is None, (blurb, end(blurb, **posted, **more))
    # The latest of the days its words list, and a holiday's name is its day (BP app backlog 140): live stories' own words,
    # each read on the day after it was posted.
    def ends(title, blurb=None, up="2026-12-23", **more):
        day = date.fromisoformat(up)
        got = news_end({"title": title, "blurb": blurb, "posted": f"{up}T18:00:00+00:00", **more}, day + timedelta(1))
        return got and got.isoformat()
    for title, blurb, up, want in (
            ("Floral shop holiday closings", "Closed Dec 25-26 and Jan 1-2.", "2026-12-24", "2027-01-02"),
            ("White Peony holiday hours", "Dec 21 to 23 9 to 8; Dec 24 8 to 11; Dec 31 9 to 4; closed Dec 25 and Jan 1.", "2026-12-16", "2027-01-01"),
            ("Golden Hour holiday hours", "Closed Dec 24, 25, Jan 1; open Dec 31, 10 AM to 4 PM", "2026-12-21", "2027-01-01"),
            ("5 Days of Christmas", "Skincare promos Dec 14 to 18; gift card bonus Dec 18 to 24.", "2026-12-11", "2026-12-24"),
            ("USPS Operation Santa: adopt a letter", "Letters end Dec 5; adopt and ship a gift by Dec 12.", "2026-11-18", "2026-12-12"),
            ("White Peony opens early Nov 20, 27", "Also Shop Small Saturday Nov 28, 9 to 4", "2026-11-19", "2026-11-28"),
            ("La Playette holiday hours", "Dec 24 11 AM-4 PM; Dec 25 closed; New Year's Eve and Day noon to close.", "2026-12-23", "2027-01-01"),
            ("O'Reilly New Year's Hours", "Thu 7:30 AM to 8 PM, Fri 9 AM to 8 PM", "2026-12-30", "2027-01-01"),
            ("Sal's Christmas hours", None, "2026-12-23", "2026-12-25"),
            ("Kay\u2019s closed Christmas Day", "Back at 7 am Saturday.", "2026-12-24", "2026-12-25"),
            ("Closed for Christmas", "Back Monday, Dec 28.", "2026-12-23", "2026-12-27"),
            ("Closed Christmas and New Year\u2019s", None, "2026-12-23", "2027-01-01"),
            ("Market closed Thanksgiving", "Bread Sunday 11/22 and Tuesday 11/24; no Backwards Bread Friday.", "2026-11-20", "2026-11-27"),
            ("Armor Animal Health closed Thanksgiving", "Open Friday with limited shipping; normal hours Nov 30.", "2026-11-20", "2026-11-29"),
            ("Mission Nutrition Thanksgiving hours", "Mon-Tue 6-2, Wed 6-4, Thu closed, Fri 6-2, Sat 8-2, Sun 9-2", "2026-11-19", "2026-11-29"),
            ("Subway holiday hours", "Open Thanksgiving, Christmas Eve and Christmas Day.", "2026-11-20", "2026-12-25"),
            ("Gift card bonus at Neighbors", "Buy $100, get a free $10 card, through Christmas Eve.", "2026-12-01", "2026-12-24"),
            ("Last-minute Christmas gifts", "Custom gift baskets, hot chocolate gifts, candles", "2026-12-18", "2026-12-24")):
        assert ends(title, blurb, up) == want, (title, ends(title, blurb, up), want)
    assert ends("Subway holiday hours", "Open Dec 24 and Christmas Day", "2026-12-02", start="2026-12-24") == "2026-12-25", "past the judge's day"
    for title, blurb, up in (  # none is over with the holiday it names
            ("Christmas bird count results", "38 kinds of birds on Christmas Day.", "2026-12-23"),
            ("New Year's resolutions classes start", None, "2026-12-29"),
            ("Prep Christmas concert online", "Watch the recorded stream of the Upper School concert.", "2026-12-24"),
            ("Christmas tree pickup dates", None, "2026-12-23"),
            ("Don Chon stays open", "A Christmas rally kept the Mexican grill going after plans to close", "2026-12-23"),
            ("Registration open for spring soccer", "The office is closed Christmas Day.", "2026-12-22"),
            ("New winter hours, closed Christmas Day", "Weekdays 8 to 4:30.", "2026-12-22"),
            ("Closed for Christmas", "We reopen in January.", "2026-12-23"),
            ("Closed for Christmas break", "The library is quiet until classes are back.", "2026-12-22"),
            ("Bad Habit Thanksgiving week hours", "Wed 2-10, closed Thursday", "2026-11-23"),
            ("Open for Christmas orders", "Cookie trays and quiche.", "2026-12-20"),
            ("New Christmas hours start tonight", "Open until 9.", "2026-12-20"),
            ("10 days until Christmas", "Shop local.", "2026-12-20"),
            ("5 days left until Christmas", "Shop local.", "2026-12-20"),
            ("Toy drive filled 300 stockings", "Neighbors gave through Christmas Eve.", "2026-12-28"),
            ("Bakery to open New Year's Day", "Its first day downtown.", "2026-12-29"),
            ("Closed Christmas Day", "Also closed 12/28.", "2026-12-23"),
            ("Closed for Christmas", "Back on the 28th.", "2026-12-23"),
            ("Christmas hours", "Closed Christmas Day, open late NYE.", "2026-12-23"),
            ("Closed Christmas Day", "See you after the holidays!", "2026-12-23"),
            ("30% off Holiday Sale", "30% off all, online and in store, code HOHOHO, free shipping", "2026-12-18"),
            ("New gift shop opens downtown", "In time for last-minute Christmas shopping.", "2026-12-19")):
        assert ends(title, blurb, up) is None, (title, ends(title, blurb, up))
    assert ends("Closing early today", "Our Christmas gift cards are in.", "2026-12-01") == "2026-12-01", "still over today"
    assert ends("Closed Christmas", "New hours Jan 5.", "2026-12-23", start="2027-01-05") is None, "never before its own day"
    r = plan([item(kind="news", title="KIDSTOP closing early today", start=None, end=None, blurb=None,
                   posted="2026-10-01T12:00:00-05:00")], [], TODAY, INTERESTS)
    assert outcome(r, 0) == "skipped" and not r["news"], "over before it was read"
    r = run([item(kind="news", title="Orchard open", start=None, end=None, blurb=f"Fri-Sun through {TODAY:%b} {TODAY.day}.")])["news"][0]
    assert r["ends_on"] == TODAY.isoformat() and r["starts_at"] is None, r
    assert run([item(kind="news", title="Orchard open", start=None, end=None, blurb="Fri-Sun.")])["news"][0]["ends_on"] is None
    assert "ends_on = coalesce(excluded.ends_on, board_items.ends_on)" in writes().read_text(), "a re-read with no date keeps the date"


def t_a_dated_news_blocks_its_repeat_until_its_day():
    made = (datetime.now(LOCAL) - timedelta(10)).isoformat()
    ahead = (datetime.now(LOCAL) + timedelta(5)).date().isoformat()
    gym = dict(kind="news", start=None, category="business", source_name="Granite City Gymnastics")
    old = {"title": "Winter gymnastics registration opens Nov 16", "source_name": "Granite City Gymnastics",
           "place_entry_id": where(None, "Granite City Gymnastics"), "source_url": "https://www.facebook.com/x/posts/1",
           "status": "published", "created_at": made}
    again = item(title="Next post", source_url=old["source_url"], **gym)
    assert plan([again], [], TODAY, INTERESTS, recent_news=[dict(old, ends_on=ahead)])["outcomes"][0][0] == "repeat"
    assert plan([again], [], TODAY, INTERESTS, recent_news=[old])["outcomes"][0][0] == "news", "no date: its week"


def t_writes_are_one_safe_call():
    r = run([item(blurb="$$ drop table x; $$"), item(kind="news", title="Closed Monday", start=None, blurb=None)])
    p = payloads(r)
    assert [len(p[k]) for k in KEYS] == [1, 1, 0, 1, 0, 0], p
    assert p["p_events"][0]["description"] == "$$ drop table x; $$", "the payload carries text as data"
    sql = to_sql(r, TODAY)
    assert sql.lstrip().startswith("--") and "select public.apply_judged(" in sql and sql.count("::jsonb") == 6, sql[:200]
    db = writes().read_text()
    assert "insert into public.event_mentions" in db and "insert into public.board_items" in db
    assert "on conflict (lower(title), source_name, coalesce(starts_at, '-infinity'::timestamptz))" in db
    assert "from public, anon, authenticated" in db and "to service_role" in db, "only the service role may write"


def t_interest_list_is_the_apps():
    ids = interest_ids()
    assert {"live_music", "families_kids", "outdoors", "volunteering"} <= set(ids), ids


WORDING = [  # (title, host, place) as read on 2026-10-14 -> (title, place) on the card
    ("College of Saint Benedict Soccer vs Hamline - Senior Night", "CSB Athletics", "St. Joseph, Minn., CSB Stadium",
     "CSB Soccer vs Hamline: Senior Night", "CSB Stadium"),
    ("College of Saint Benedict Track and Field vs CSB/SJU", "CSB Athletics", "Collegeville, Minn., The Donald McNeely Spectrum",
     "CSB Track and Field Meet", "The Donald McNeely Spectrum, Collegeville"),
    ("Saint John's University Football vs Concordia (Homecoming)", "SJU Athletics", "Collegeville, Minn., Clemens Stadium",
     "SJU Football vs Concordia: Homecoming", "Clemens Stadium, Collegeville"),
    ("Saint John's University Rugby vs North Dakota State - SJU Red", "SJU Athletics", "Collegeville, Minn. / Radio Towers",
     "SJU Rugby vs North Dakota State: SJU Red", "Radio Towers, Collegeville"),
    ("Saint John's University Basketball vs St. Cloud State (Exhibition)", "SJU Athletics", "Collegeville, Minn., Sexton Arena",
     "SJU Basketball vs St. Cloud State: Exhibition", "Sexton Arena, Collegeville"),
    ("Cathedral Boys Hockey vs Academy of Holy Angels", "Cathedral High School", "Municipal Athletic Complex",
     "Cathedral Boys Hockey vs Academy of Holy Angels", "Municipal Athletic Complex"),  # not "Boys Hockey vs …" (2026-12-24)
    ("CSB+SJU Jazz Ensemble", "CSB SJU", "Colman Theatre, Benedicta Arts Center",
     "Jazz Ensemble", "Colman Theatre, Benedicta Arts Center"),
    ("CSB/SJU Jazz Ensemble", "City of St. Joseph", "", "CSB SJU Jazz Ensemble", ""),
    ("CSB and SJU Choir", "City of St. Joseph", "", "CSB SJU Choir", ""),
    ("Homecoming 2026", "CSB SJU Campus Events", "", "Homecoming", ""),
    ("2026 Clemens Lecture", "CSB SJU Campus Events", "Benedicta Arts Center, College Avenue South, Saint Joseph, MN",
     "Clemens Lecture", "Benedicta Arts Center"),
    ("Plant Bingo benefiting Angel Reins Stable ($30)", "Milk & Honey Ciders", "Milk & Honey Ciders, 11738 County Road 51",
     "Plant Bingo for Angel Reins Stable", "Milk & Honey Ciders"),
    ("Joint Planning Board (as needed)", "City of St. Joseph", "75 Callaway Street East St. Joseph MN 56374",
     "Joint Planning Board", "75 Callaway Street East"),
    ("Festival of Cultures (FOC)", "CSB SJU Campus Events", "", "Festival of Cultures", ""),
    ("No School - Teacher Workshop (Half Day - Morning)", "Kennedy Community School", "",
     "No School: Teacher Workshop, Half Day, Morning", ""),
    ("Farmers' Market final day (Fridays through Oct 16)", "St. Joseph Farmers' Market", "", "Farmers' Market final day", ""),
    ("“The Ladder of Divine Graces”", "Saint Benedict's Monastery", "", "The Ladder of Divine Graces", ""),
    ("Advent Sacred Pause • Virtual", "Saint Benedict's Monastery", "", "Advent Sacred Pause", ""),
    ("Popcorn Fridays @ The Learning Commons", "CSB SJU Libraries", "Learning Commons", "Popcorn Fridays at the Learning Commons",
     "Learning Commons"),
    ("Biology/Biochemistry Exploration Fair", "CSB SJU Campus Events", "", "Biology Biochemistry Exploration Fair", ""),
    ("What it Means to Be a Two-Spirit Influencer: A Story of Social Media and Community", "CSB SJU Campus Events",
     "Gorecki Center at the College of Saint Benedict, College Avenue South, Saint Joseph, MN",
     "What it Means to Be a Two-Spirit Influencer", "Gorecki Center"),
    ("CSB Figure Skating Club Performance", "CSB SJU Campus Events", "MUNICIPAL ATHLETIC COMPLEX, Veterans Drive, St. Cloud, MN",
     "CSB Figure Skating Club Performance", "Municipal Athletic Complex, St. Cloud"),
    ("Free Art Prints from The Saint John's Bible", "CSB SJU Campus Events", "Liturgical Press, Saint John's Road, Collegeville, MN, USA",
     "Free Art Prints from The Saint John's Bible", "Liturgical Press, Collegeville"),
    # "w/" is "with", and a band's name: "Stuck w Vee" was no one's (watch-every-place 50).
    ("Stuck w/Vee Acoustic", "La Playette", "", "Stuck w/Vee Acoustic", ""),
    ("6-8 Wrestling w/ Pierz and SRR", "Kennedy Community School", "", "6-8 Wrestling w/ Pierz and SRR", ""),
    ("Park Commission Meeting", "Stearns County", "29709 Kipper Road, St Joseph", "Park Commission Meeting", "29709 Kipper Road"),
    ("Fare for All", "City of St. Joseph", "610 County Rd 2 St. Joseph MN 56374", "Fare for All", "610 County Rd 2"),
    ("Christmas Treasure Sale", "Church of Saint Joseph", "Church of Saint Joseph", "Christmas Treasure Sale",
     "Church of Saint Joseph"),
    # Kennedy's title names the place in the town (inside-cards 44).
    ("PTO Meeting at The House in Saint Joseph", "Kennedy Community School", "The House in Saint Joseph",
     "PTO Meeting at The House in Saint Joseph", "The House"),
    # The show, not who puts it on: it was cut to "Kennedy Theater presents" (watch-every-place 70).
    ("Kennedy Theater presents: High School Musical Jr.", "Apollo High School", "Apollo High School Auditorium",
     "High School Musical Jr.", "Apollo High School Auditorium"),
    ("The Nolan Lecture", "Saint John's School of Theology", "Saint John's University, Abbey Plaza, Collegeville, MN",
     "The Nolan Lecture", "SJU, Collegeville"),
]


def t_wording():
    for title, host, place, want_title, want_place in WORDING:
        event = not GAME_TITLE.match(title)  # a game keeps its night's name, as the writer sends it
        got = (tidy_title(title, host, event), tidy_place(place))
        assert got == (want_title, want_place), (title, got)
        assert (tidy_title(got[0], host, event), tidy_place(got[1])) == got, f"tidying twice changes {title!r}"
        assert "/" not in got[0].replace("w/", ""), got
    r = run([item(title="Advent Sacred Pause • Virtual", place="104 Chapel Lane, Saint Joseph, MN"),
             item(title="College of Saint Benedict Soccer vs Hamline", place="St. Joseph, Minn., CSB Stadium",
                  start="2026-10-25T16:00:00-05:00", source_name="CSB Athletics")])
    assert [(g["row"]["title"], g["row"]["location"]) for g in r["events"]] == [
        ("Advent Sacred Pause", "Online"), ("CSB Soccer vs Hamline", "CSB Stadium")], r["events"]
    assert r["events"][0]["row"]["source_uid"].endswith(":advent-pause-sacred-virtual"), "the id keeps the source's words"
    for place, town, want in (("#duluthmn #superiorwi: The Harbor Lofts", "St. Joseph", "The Harbor Lofts"),
                              ("St. Joseph, MN: Clemens Library", "St. Joseph", "Clemens Library"),
                              ("Sartell: Oak Ridge Early Learning Center", "Sartell", "Oak Ridge Early Learning Center"),
                              ("#duluthmn:", "St. Joseph", ""),
                              ("Long Prairie-Grey Eagle High School: Main Gym", "Long Prairie",
                               "Long Prairie-Grey Eagle High School: Main Gym"),
                              ("15 E Minnesota St #107", "St. Joseph", "15 E Minnesota St #107"), (None, "St. Joseph", None)):
        assert without_town_start(place, town) == want, place
    tagged = run([item(place="#duluthmn #superiorwi: The Harbor Lofts"), item(title="Fair", town=None, place="St. Joseph Mn: Clemens Library")])
    assert [g["row"]["location"] for g in tagged["events"]] == ["The Harbor Lofts", "Clemens Library"], "a flag's town start stays off the card"
    news = run([item(kind="news", title="Farmers' Market — National Farmers Market Week, every stall open", start=None)])
    assert news["news"][0]["title"] == "Farmers' Market: National Farmers Market Week, every stall open", news["news"]
    reworded = listed(title="College of Saint Benedict Soccer vs Hamline", event_date="2026-10-25", start_time="4 PM",
                      location="St. Joseph, Minn., CSB Stadium", source_name="CSB SJU", source_uid="board:x")
    assert run([item(title="CSB Soccer vs Hamline", start="2026-10-25T16:00:00-05:00", place="CSB Stadium",
                     source_name="CSB Athletics", source_uid="9")], [reworded])["events"][0]["id"] == reworded["id"], \
        "a reworded copy still merges with the source's own words"


def t_game():
    """A game's sport, teams and special night, from the league's reader or a campus title (real
    titles, 2026-10-20); a meet or a finale is no game."""
    league = item(title="Sartell Girls Soccer vs Sauk Rapids-Rice", place="Sartell High School", town="Sartell",
                  area="game", source_name="Sartell High School", source_url="https://www.mshsl.org/group/504/full-schedule",
                  interest="watch_sports", game={"sport": "Girls Soccer", "teams": ["Sartell", "Sauk Rapids-Rice"]})
    campus = lambda title, host="SJU Athletics": item(title=title, place="Clemens Stadium", town="Collegeville",
                                                      area="campus", source_name=host, interest="watch_sports")
    rows = {g["row"]["title"]: g["row"] for g in run([
        league,
        campus("Saint John's University Football vs Concordia (Homecoming)"),
        campus("College of Saint Benedict Soccer vs Hamline - Senior Night", "CSB Athletics"),
        campus("SJU Rugby vs North Dakota State: SJU Red"),
        campus("CSB Swim and Dive vs Macalester", "CSB Athletics"),
        campus("CSB Cross Country vs Fall Finale", "CSB Athletics"),
        campus("SJU Cross Country vs Saint John's Fall Finale"),
        campus("SJU Soccer vs #21 Carleton"),
        item(title="Bad game line", game={"sport": "Soccer", "teams": ["Sartell"]}),
        item(title="Pumpkin Carving", start="2026-10-25T12:00:00-05:00", game="Soccer"),
        item()])["events"]}
    game = lambda t: tuple(rows[t][k] for k in ("sport", "team_ids", "team_names", "occasion"))
    assert game("Sartell Girls Soccer vs Sauk Rapids-Rice") == (
        "Girls Soccer", ["sartell", "sauk-rapids-rice"], ["Sartell", "Sauk Rapids-Rice"], None)
    assert game("SJU Football vs Concordia: Homecoming") == (
        "Football", ["saint-johns", "concordia"], ["Saint John's", "Concordia"], "Homecoming")
    assert game("CSB Soccer vs Hamline: Senior Night") == (
        "Soccer", ["saint-benedict", "hamline"], ["Saint Benedict", "Hamline"], "Senior Night")
    assert game("SJU Rugby vs North Dakota State: SJU Red")[1:] == (
        ["saint-johns", "north-dakota-state"], ["Saint John's", "North Dakota State"], "SJU Red")
    assert game("CSB Swim and Dive vs Macalester")[0] == "Swim and Dive", "a dual meet is two teams"
    assert game("SJU Soccer vs #21 Carleton")[1] == ["saint-johns", "carleton"], "a ranking is not the name"
    for meet in ("CSB Cross Country vs Fall Finale", "SJU Cross Country vs Saint John's Fall Finale", "Plant Bingo",
                 "Bad game line", "Pumpkin Carving"):
        assert game(meet) == (None, None, None, None), meet
    assert team_id("UW-River Falls") == "uw-river-falls" and team_id("St. Cloud State") == "st-cloud-state"
    sql = writes().read_text()
    assert "insert into public.teams (id, name, short_name)" in sql, "a new opponent gets its row"


def t_followers_only():
    """A Bound Event for followers only keeps its mark and activity; one a public page lists too is
    everyone's; a level in the title keeps a JV game apart from varsity (school-activities 03)."""
    game = dict(place="Apollo High School", town="St. Cloud", area="game", source_name="Apollo High School",
                interest="watch_sports", start="2026-10-23T19:00:00-05:00")
    jv = item(title="Brainerd Volleyball vs Apollo · JV", source_url="https://gobound.com/a11", source_uid="bound:a11",
              followers_only=True, activity_team="apollo", activity_name="Volleyball, Girls", **game)
    varsity = item(title="Brainerd Volleyball vs Apollo", source_url="https://www.mshsl.org/x", **game)
    rows = [g["row"] for g in run([jv, varsity])["events"]]
    assert [(r["title"], r["followers_only"], r["activity_team"], r["activity_name"]) for r in rows] == [
        ("Brainerd Volleyball vs Apollo · JV", True, "apollo", "Volleyball, Girls"),
        ("Brainerd Volleyball vs Apollo", False, None, None)], rows
    concert = dict(title="Fall Choir Concert", place="Apollo High School", town="St. Cloud", area="announced",
                   start="2026-10-23T19:00:00-05:00", interest=None)
    both = run([item(source_name="Apollo High School", source_url="https://gobound.com/c1", source_uid="bound:c1",
                     followers_only=True, activity_team="apollo", activity_name="Choir", **concert),
                item(source_name="St. Cloud Area School District", source_url="https://isd742.org/x", **concert)])
    assert [(g["row"]["followers_only"], g["row"]["activity_name"]) for g in both["events"]] == [(False, "Choir")], \
        "everyone's, and still the choir's whichever page's row it is"
    assert run([item(followers_only="yes")])["outcomes"][0] == ("skipped", "invalid: followers_only must be true or false")
    public = run([dict(jv, source_uid="bound:a11")], [listed(title=jv["title"], event_date="2026-10-23", start_time="7 PM",
                 location="Apollo High School, St. Cloud", source_name="Apollo High School", source_uid="bound:a11",
                 followers_only=False)])
    assert "followers_only" not in payloads(public)["p_events"][0], "once public, stays public: the plan sends no change"


def t_teams_from_their_names():
    """A game's two names are looked up in the teams' names. A name no team goes by makes a team when a schedule
    wrote it, once, and is reported (Jesse, 2026-11-05), and a cut-off or placeholder name makes none."""
    teams = {"kennedy": "kennedy", "kennedy-community-ms": "kennedy", "stride-academy": "stride-academy",
             "saint-johns": "saint-johns", "carleton": "carleton", "willmar": "willmar",
             "north-junior-high": "north-junior-high", "sartell": "sartell"}
    g = lambda title, names, uid="": item(
        title=title, place="Kennedy Community School", area="game", source_name="Kennedy Community School",
        source_uid=uid, interest="watch_sports", game={"sport": "Girls Basketball", "teams": names})
    r = plan([g("Kennedy Girls Basketball vs Stride Academy", ["Kennedy Community MS (Middle", "Stride Academy"]),
              g("Kennedy Girls Basketball vs Holdingford", ["Kennedy", "Holdingford"]),
              g("Kennedy Girls Basketball vs Breck", ["Kennedy", "Breck School"], "bound:a"),
              g("Sartell Girls Basketball vs Breck", ["Sartell", "Breck"], "mshsl:1:b"),
              g("Sartell Girls Basketball vs Breck School", ["Sartell", "Breck School"], "bound:b2"),
              g("Kennedy Girls Basketball vs Willmar", ["Kennedy", "Willmar MS"], "bound:c"),
              g("Kennedy Girls Basketball vs North", ["Kennedy", "North Junior High"], "bound:d"),
              g("Kennedy Girls Basketball vs West", ["Kennedy", "West Junior High"], "bound:e"),
              g("Kennedy Girls Basketball vs Heritage", ["Kennedy", "Heritage Christian Academy Maple Grove"], "bound:f"),
              g("Kennedy Girls Basketball vs Litchfield", ["Kennedy", "Litchfield-Dassel-Cokato"], "bound:g"),
              *[g(f"Kennedy Girls Basketball vs {n}", ["Kennedy", n], f"bound:no{i}") for i, n in enumerate(
                  ("TBD", "Winner of Game 3", "Section 6AA #2", "Tournament", "Quad", "Girls Varsity", "Pool A"))],
              item(title="SJU Soccer vs #21 Carleton", place="Clemens Stadium", town="Collegeville", area="campus",
                   source_name="SJU Athletics", interest="watch_sports")], [], TODAY, INTERESTS, teams=teams)
    rows = {e["row"]["title"]: e["row"] for e in r["events"]}
    assert rows["Kennedy Girls Basketball vs Stride Academy"]["team_ids"] == ["kennedy", "stride-academy"], "a cut-off alias"
    assert rows["SJU Soccer vs #21 Carleton"]["team_ids"] == ["saint-johns", "carleton"]
    judge = rows["Kennedy Girls Basketball vs Holdingford"]
    assert judge["team_ids"] is None and judge["sport"] is None, "the judge's name makes no team"
    assert [n for n in r["notes"] if n.startswith("who is this: 'Holdingford'")], r["notes"]
    breck = rows["Kennedy Girls Basketball vs Breck"]
    assert breck["team_ids"] == ["kennedy", "breck"] and breck["team_names"] == ["Kennedy", "Breck"], "its kind off"
    assert rows["Sartell Girls Basketball vs Breck"]["team_ids"] == ["sartell", "breck"], "the next spelling finds it"
    assert rows["Sartell Girls Basketball vs Breck School"]["team_names"] == ["Sartell", "Breck"], "one name each run"
    assert sum(n.startswith("new team: 'Breck'") for n in r["notes"]) == 1, "reported once"
    assert "breck" not in teams, "a plan leaves its caller's teams as they were, so the next plan of the same save says the same"
    assert rows["Kennedy Girls Basketball vs Willmar"]["team_ids"] == ["kennedy", "willmar"], "a school's kind folds"
    assert rows["Kennedy Girls Basketball vs North"]["team_ids"] == ["kennedy", "north-junior-high"], "its own name wins"
    assert rows["Kennedy Girls Basketball vs West"]["team_ids"] == ["kennedy", "west-junior-high"], "a direction keeps its kind"
    assert rows["Kennedy Girls Basketball vs Heritage"]["team_shorts"][1] == "Heritage Christian", "cut at a word"
    assert rows["Kennedy Girls Basketball vs Litchfield"]["team_shorts"][1] == "Litchfield", "a co-op's first school"
    assert team_short("Minneapolis Southwest") == "Mpls Southwest" and team_short("Minneapolis North") == "Minneapolis North"
    for n in ("TBD", "Winner of Game 3", "Section 6AA #2", "Tournament", "Quad", "Girls Varsity", "Pool A"):
        assert rows[f"Kennedy Girls Basketball vs {n}"]["team_ids"] is None, n
        assert [x for x in r["notes"] if x.startswith(f"who is this: {n!r}")], n
    assert could_be_a_team("Tri-City United") and could_be_a_team("St. Paul Johnson") and could_be_a_team("Paynesville Area-EVW")
    assert r["teams_checked"] and not run([])["teams_checked"]
    assert team_key("#21 Saint John's") == "saint-johns" and team_key("Kennedy Community MS (Mid") == "kennedy-community-ms"
    assert team_key("St. Cloud Tech (Varsity) (Time TBA)") == "st-cloud-tech"

    class Db:
        rest = staticmethod(lambda *_: [
            {"id": "brainerd-little-falls", "name": "Brainerd-Little Falls", "short_name": "Brainerd", "aliases": []},
            {"id": "brainerd", "name": "Brainerd", "short_name": "Brainerd", "aliases": ["Forestview MS"]},
            {"id": "centennial-spring-lake-park", "name": "Centennial-Spring Lake Park", "short_name": "Centennial", "aliases": []},
            {"id": "gustavus-adolphus", "name": "Gustavus Adolphus", "short_name": "Gustavus", "aliases": []}])
    known = known_teams(Db)
    assert known["brainerd"] == "brainerd" and known["brainerd-little-falls"] == "brainerd-little-falls", known
    assert known["forestview-ms"] == "brainerd", "an alias still counts"
    assert "centennial" not in known and known["gustavus"] == "gustavus-adolphus", "a co-op's short name isn't looked up"


def t_one_place_two_names():
    old = listed_facts({"event_date": "2026-11-09", "start_time": "6 PM", "location": "75 Callaway St E",
                        "source_name": "City of St. Joseph", "title": "Planning Commission"})
    new = listed_facts({"event_date": "2026-11-09", "start_time": "6 PM", "location": "City Hall",
                        "source_name": "City of St. Joseph", "title": "Planning Commission"})
    assert old["entry"] and same_event(old, new), (old, new)


# Smooth-mornings 08's real cases: one Event from two hosts.
SISTERS = dict(title="All Hallows' Eve Procession", start="2026-10-31", end=None, all_day=True, place="Monastic Cemetery",
               source_name="Sisters of the Order of Saint Benedict", source_url="https://sbm.osb.org/events/",
               interest=None, size="everyday")
CAMPUS = dict(SISTERS, title="All Hallow's Eve Procession", start="2026-10-31T16:30:00-05:00", all_day=False,
              place="Saint Benedict's Monastery", source_name="Saint Benedict's Monastery",
              source_url="https://my.csbsju.edu/public/events/4852763", source_uid="4852763")
TOAST = dict(start="2026-11-06T18:00:00-06:00", end=None, interest=None, size="everyday")
JOETOWN = item(title="Twinkle & Toast", place="25 First Ave NW", source_name="JoeTown",
               source_url="https://www.joetown.org/events", **TOAST)
WR_HOME = item(title="Twinkle & Toast", place="WR Home & Clothing Co.", source_name="W|R Home Company",
               source_url="https://wrhomecompany.com/pages/events", **dict(TOAST, start="2026-11-06", all_day=True))
PEONY = item(title="Twinkle & Toast: Holiday Launch", place="White Peony and WR Home", source_name="White Peony Boutique",
             source_url="https://whitepeonyboutique.com/pages/events", **TOAST)


def t_two_hosts_one_place_inside_another():
    """The procession (Oct 28): the sisters' site all day at Monastic Cemetery, the campus calendar 4:30 PM at
    Saint Benedict's Monastery. A place the registry doesn't know, from the host the other copy names, is on
    that host's grounds: one Event at 4:30 PM, the other copy its Mention."""
    r = run([item(**SISTERS), item(**CAMPUS)])
    assert len(r["events"]) == 1 and [o[0] for o in r["outcomes"]] == ["merged", "published"], r["outcomes"]
    g = r["events"][0]
    assert (g["row"]["start_time"], g["row"]["all_day"], g["row"]["location"]) == ("4:30 PM", False, "Saint Benedict's Monastery")
    assert len(payloads(r)["p_mentions"]) == 2, payloads(r)["p_mentions"]
    listed_first = listed(title="All Hallow's Eve Procession", event_date="2026-10-31", start_time=None, all_day=True,
                          location="Monastery cemetery", source_name=SISTERS["source_name"], source_uid="page:x")
    g = run([item(**CAMPUS)], [listed_first])["events"][0]
    assert g["id"] == listed_first["id"] and g["row"]["start_time"] == "4:30 PM", "listed all day, it takes the time"


def t_two_hosts_an_address_names_its_shops():
    """Twinkle & Toast (Nov 6), from three hosts: JoeTown at "25 First Ave NW", W|R Home all day at its shop,
    White Peony at "White Peony and WR Home". The address is both shops' building and the line names both
    shops: one Event, whichever copy comes first."""
    r = run([JOETOWN, WR_HOME, PEONY])
    assert len(r["events"]) == 1 and len(r["events"][0]["mentions"]) == 3, [g["row"]["title"] for g in r["events"]]
    assert len(run([PEONY, WR_HOME])["events"]) == 1, "White Peony's line names W|R Home's shop too"
    # The other host's name and a weekday say nothing of which event it is.
    named = run([PEONY, dict(WR_HOME, title="Free Twinkle & Toast at White Peony Friday")])
    assert len(named["events"]) == 1, named["outcomes"]


def t_two_hosts_copy_kept():
    """The copy kept: the place's own host's over JoeTown's calendar, then a timed one; Jesse kept White Peony's
    (Oct 29). Kept all day, the Event still takes the time another copy gives."""
    row = run([JOETOWN, WR_HOME, PEONY])["events"][0]["row"]
    assert (row["title"], row["source_name"], row["start_time"]) == ("Twinkle & Toast: Holiday Launch", PEONY["source_name"], "6 PM")
    row = run([JOETOWN, WR_HOME])["events"][0]["row"]
    assert (row["source_name"], row["start_time"], row["all_day"]) == ("W|R Home Company", "6 PM", False), row
    # Only its own day's time: an official all-day copy a day later (one by the all-day rule) stays all day.
    days = [item(source_name="Newsleaders", trust="secondhand", start="2026-10-31", end=None, all_day=True),
            item(start="2026-11-01", end=None, all_day=True),
            item(source_name="City of St. Joseph", trust="secondhand", start="2026-10-31T16:00:00-05:00", end=None)]
    g = run(days)["events"]
    assert len(g) == 1 and (g[0]["row"]["event_date"], g[0]["row"]["all_day"]) == ("2026-11-01", True), g[0]["row"]


def t_two_hosts_maybe_the_same():
    """Sunny Mary Meadow's Nov 3 market as "Indoor Farmers Market" in The Bloom Room (its event room) and "Holiday
    Market": the day, place and time match but the names only share a word, so both stay and Jesse is asked.
    Splintered Harmony at Krewe (Oct 26) shares its name's words with Flour & Flower's Paint & Sip, not all of
    them, an hour and a half later: both stay, under "Maybe the same"."""
    market = dict(start="2026-11-03T15:00:00-06:00", end=None, source_name="Sunny Mary Meadow", interest=None,
                  source_url="https://sunnymarymeadow.com/events/")
    r = run([item(title="Indoor Farmers Market", place="The Bloom Room", **market),
             item(title="Holiday Market", place="Sunny Mary Meadow", **market)])
    assert len(r["events"]) == 2 and any("kept apart: 'Holiday Market' and 'Indoor Farmers Market'" in n
                                         for n in r["notes"]), r["notes"]
    r = run([item(title="Splintered Harmony Release Party", place="Krewe", source_name="Krewe",
                  start="2026-10-26T17:00:00-05:00", end=None, source_url="https://krewemn.com/saint-joseph-krewe-restaurant-events"),
             item(title="Paint & Sip: Court of Splintered Harmony", place="Krewe Restaurant", source_name="Flour & Flower Bakery",
                  start="2026-10-26T18:30:00-05:00", end=None, source_url="https://www.instagram.com/p/splintered/")])
    assert len(r["events"]) == 2 and any("Splintered Harmony" in n for n in r["notes"] if n.startswith("kept apart")), r["notes"]


def t_the_host_is_who_puts_it_on():
    """BP app right-host, from live rows of 2027-01-01 (moved to this file's autumn): an Event is under who puts it on,
    never the building it is in nor the calendar that listed it."""
    def of(name, url, uid, **kw):
        return item(source_name=name, source_url=url, source_uid=uid, town="St. Cloud", area="announced", interest=None, **{"blurb": None, **kw})
    at = dict(start="2026-11-13T19:00:00-06:00", place="Apollo High School Auditorium")
    apollo = lambda title, uid="969757_a", **kw: of("Apollo High School", "https://apollo.isd742.org/calendar?cal_date=2026-11-01", uid,
                                                    title=title, **{**at, "end": "2026-11-13T21:00:00-06:00", "own_calendar": True, **kw})
    kennedy = lambda title, uid="1022285_a", **kw: of("Kennedy Community School", "https://kennedy.isd742.org/calendar?cal_date=2026-11-01", uid,
                                                      title=title, **{**at, "end": "2026-11-13T20:00:00-06:00", "own_calendar": True, **kw})
    K, A, D = "Kennedy Community School", "Apollo High School", "District 742"
    show, theirs = apollo("Kennedy Theater presents: High School Musical Jr."), kennedy("High School Musical at Apollo")

    def rows(items, old=()):
        r = run(items, old)
        return r, [(g["row"]["source_name"], g["row"]["title"], g["row"]["collab_entry_ids"]) for g in r["events"] if g["row"]]
    # New, on Apollo's calendar alone: Kennedy's, at Apollo, and the report says so; its listing stays Apollo's Mention.
    r, got = rows([show])
    assert got == [(K, "High School Musical Jr.", [])], got
    new = r["events"][0]
    assert (new["row"]["location"], new["row"]["source_uid"], new["row"]["end_at"]) == (at["place"] + ", St. Cloud", "969757_a", "2026-11-13T21:00:00-06:00"), new["row"]
    assert [m["source_name"] for m in new["mentions"]] == [A] and any(n.startswith("host: 'High School Musical Jr.'") for n in r["notes"]), r["notes"]
    sent = payloads(r)
    assert (sent["p_events"][0]["source_name"], sent["p_mentions"][0]["event_source_name"], sent["p_mentions"][0]["source_name"]) == (K, K, A), sent
    # With Kennedy's own listing too, either one first: one Event, Kennedy's, no co-host, its end Kennedy's.
    for both in ([show, theirs], [theirs, show]):
        r, got = rows(both)
        assert [g[::2] for g in got] == [(K, [])] and r["events"][0]["row"]["end_at"] == "2026-11-13T20:00:00-06:00", got
    # Live under Apollo already, then both read: the name is put right, and nothing else of its listing.
    said = lambda source, uid: dict(source_name=source, source_url="https://x/" + uid, source_uid=uid, trust="official", sure=True)
    was = listed(title="High School Musical Jr.", event_date="2026-11-13", start_time="7 PM", end_at="2026-11-13T21:00:00-06:00",
                 location=at["place"] + ", St. Cloud", place_entry_id="apollo-high-school", source_name=A, source_uid="969757_a",
                 source_url=show["source_url"], shows_from="2026-10-30", followers_only=False, mentions=[said(A, "969757_a")])
    r, _ = rows([show, theirs], [was])
    assert [(o["source_name"], n) for o, n in r["hosts"]] == [(A, {"source_name": K})], r["hosts"]
    assert len(r["events"]) == 1 and r["events"][0]["change"].get("end_at") == "2026-11-13T20:00:00-06:00", r["events"][0]["change"]
    from morning_run import FakeDb
    db = FakeDb(answers={"rpc/right_host": "changed"})
    assert take_over(r, db) == [f"- Its own host now: 2026-11-13 High School Musical Jr. ({K}, was {A})"]
    assert [(p, b) for _, p, b in db.writes()] == [("rpc/right_host", {"p_event": was["id"], "p_was": A, "p_now": K})], db.writes()
    # The next mornings it is Kennedy's under Apollo's id: both listings, or either alone, change nothing and add nothing.
    now = dict(was, source_name=K, end_at="2026-11-13T20:00:00-06:00", mentions=[said(A, "969757_a"), said(K, "1022285_a")])
    first = dict(now, mentions=[said(A, "969757_a")])  # Kennedy's calendar lists it for the first time
    reworded = kennedy("High School Musical Performance at Apollo")  # known by its id
    # Apollo's calendar gave the listing a new id (its hours are in it): its link still says whose it is. Apollo's alone: the end
    # stays the one Kennedy gave.
    moved = dict(now, mentions=[dict(said(A, "969757_b"), source_url=show["source_url"]), said(K, "1022285_a")])
    bare = apollo("High School Musical Jr.", "969757_b")
    assert lister(moved) == A and lister(dict(moved, mentions=[])) == K
    for items, old in (([show, reworded], now), ([show, theirs], now), ([theirs, show], now), ([theirs], now), ([show, theirs], first), ([theirs], first),
                       ([show], now), ([bare, theirs], moved), ([bare], moved)):
        r, _ = rows(items, [old])
        assert len(r["events"]) == 1 and not r["hosts"] and not r["events"][0].get("change"), (r["hosts"], [g.get("change") for g in r["events"]])
    # One put right by hand stays, whatever the title says.
    assert not run([show], [dict(was, source_name="Recreo", judge_was={"source_name": A})])["hosts"]
    # So does one put back under its lister, and one put under the host whose own listing it is: no co-host, its own end.
    for by_hand in (dict(was, judge_was={"source_name": K}), dict(now, source_uid="1022285_a", source_url=theirs["source_url"], judge_was={"source_name": A})):
        r, _ = rows([show, theirs], [by_hand])
        assert not r["hosts"] and not (r["events"][0].get("change") or {}).get("collab_entry_ids"), (r["hosts"], r["events"][0]["change"])
    assert "end_at" not in (r["events"][0].get("change") or {}), r["events"][0]["change"]
    # When Apollo moves the show, its new end comes too.
    later = dict(apollo("High School Musical Jr."), start="2026-11-13T18:00:00-06:00", end="2026-11-13T20:30:00-06:00")
    assert run([later], [now])["events"][0]["change"].get("end_at") == "2026-11-13T20:30:00-06:00"
    # The district's own item on Kennedy's page (read_events `calendars`).
    board = kennedy("School Board Meeting", "1010478_a", place="District Administration Office", own_calendar=False, marked_host=D)
    assert rows([board])[1] == [(D, "School Board Meeting", [])], rows([board])[1]
    listed_board = dict(was, title="School Board Meeting", location="District Administration Office", source_name=K, source_uid="1010478_a",
                        place_entry_id="st-cloud-area-school-district-742", mentions=[said(K, "1010478_a")])
    assert [n for _, n in run([board], [listed_board])["hosts"]] == [{"source_name": D}]
    # Two schools' one concert: both, the building's school first, whichever listed it first; live already, the co-host joins.
    north = "Northside Orchestra Concert"
    bound = apollo(north, "bound:h1", own_calendar=False)
    for both in ([bound, kennedy(north)], [kennedy(north), bound]):
        assert rows(both)[1] == [(A, north, ["kennedy-community-school"])], rows(both)[1]
    r = run([bound, kennedy(north)], [dict(was, title=north, source_uid="bound:h1", mentions=[said(A, "bound:h1")])])
    assert r["events"][0]["change"]["collab_entry_ids"] == ["kennedy-community-school"] and not r["hosts"], r["events"][0]["change"]
    assert rows([bound])[1] == [(A, north, [])], "one school's listing: its own"
    assert rows([bound, kennedy(north, own_calendar=False)])[1] == [(A, north, [])], "not on the other school's own calendar"
    # A title that names one school is that one's; a meet, and a district night on three calendars, are nobody's two.
    assert rows([apollo("Apollo Choir Concert"), kennedy("Apollo Choir Concert")])[1] == [(A, "Apollo Choir Concert", [])]
    assert rows([apollo("Knowledge Bowl Meet"), kennedy("Knowledge Bowl Meet")])[1] == [(A, "Knowledge Bowl Meet", [])]
    info = "Apollo Parent Info Session"
    assert rows([apollo(info), kennedy(info, own_calendar=False, marked_host=D), of("Tech High School", "https://tech.isd742.org/calendar",
                                                                                   "3_a", title=info, own_calendar=True, **at)])[1] == [(D, info, [])]
    # A theater sells its own season: it is the host, whoever presents (Jesse, 2026-12-31). A name nobody knows says nothing.
    stage = of("Paramount Center for the Arts", "https://paramountarts.org/event/x", "p1", title="Great River Chorale presents: Home for the Holidays",
               start="2026-11-14T19:00:00-06:00", place="Paramount Center for the Arts")
    P = "Paramount Center for the Arts"
    assert rows([stage])[1] == [(P, "Home for the Holidays", [])], rows([stage])[1]
    # Nor does the choir's own page, listing it too, take it from the theater: new, or live already.
    choir = of("Great River Chorale", "https://www.greatriverchorale.org/concerts", "", title="Great River Chorale presents: Home for the Holidays",
               start="2026-11-14T19:00:00-06:00", place=P)
    sold = listed(title="Home for the Holidays", event_date="2026-11-14", start_time="7 PM", end_at=None, location=P + ", St. Cloud", source_name=P,
                  place_entry_id=places()[place_key(P)], source_uid="p1", source_url=stage["source_url"], shows_from="2026-10-30",
                  followers_only=False, mentions=[dict(said(P, "p1"), source_url=stage["source_url"])])
    assert [g[0] for g in rows([stage, choir])[1]] == [P] and not run([stage, choir], [sold])["hosts"], rows([stage, choir])[1]
    assert rows([apollo("The Drama Kids present: Grease")])[1] == [(A, "Grease", [])] or rows([apollo("The Drama Kids present: Grease")])[1][0][0] == A
    # A host with no page in the app keeps the Event where it was, and the report says so.
    r["hosts"] = [(was, {"source_name": "Great River Chorale"})]
    assert take_over(r, FakeDb(answers={"rpc/right_host": "no page"}))[0].startswith("- Its host has no page in the app")
    assert take_over(r, FakeDb(answers={"rpc/right_host": "gone"})) == [f"[hosts] High School Musical Jr. stays under {A}: gone"]


def t_title_names_other_host():
    """BP app backlog 61: JoeTown's post, written under Krewe as "Flour & Flower Pizza Night" (Dec 14, 5 PM, at Krewe),
    and Flour & Flower Bakery's own "Pizza night" (Dec 14, all day, at the bakery): two places, so two_hosts said
    nothing, and the Dec 8 evening check's note never reached the report. A title naming the other host is "maybe",
    and the listed pair is kept apart again for the morning report."""
    bakery = listed(id="7c530fce", title="Pizza night", event_date="2026-12-14", start_time=None, all_day=True,
                    location="Flour & Flower Bakery", source_name="Flour & Flower Bakery", source_uid="page:2026-12-14:night-pizza")
    krewe = dict(start="2026-12-14T17:00:00-06:00", end=None, place="Krewe", source_name="Krewe", interest=None,
                 source_url="https://www.instagram.com/joetownmn")
    party = item(title="Flour & Flower Pizza Party", **krewe)  # no title inside the other: only the host's name ties them
    at_krewe = lambda title, host="Krewe": listed_facts(listed(title=title, event_date="2026-12-14", start_time="5 PM", location="Krewe",
                                                             source_name=host, source_uid="page:x"))
    assert two_hosts(listed_facts(bakery), at_krewe("Flour & Flower Pizza Night")) == "maybe"
    r = run([party], [bakery])
    assert outcome(r, 0) == "published" and any("'Flour & Flower Pizza Party' and 'Pizza night'" in n for n in r["notes"]), r["notes"]
    assert two_hosts(listed_facts(dict(bakery, event_date="2026-12-15")), at_krewe("Flour & Flower Pizza Night")) is None, \
        "another day: two"
    cuts = listed_facts(dict(bakery, title="Toy Drive", location="2nd Avenue Cuts", source_name="2nd Avenue Cuts"))
    assert two_hosts(cuts, at_krewe("Danzl's Barber Shop Toy Drive")) == "maybe" and two_hosts(cuts, at_krewe("Barber Toy Drive")) is None, \
        "a name the registry knows it by (aka) names it too"
    alone = item(title="Pizza Party", **krewe)
    assert not any(n.startswith("kept apart") for n in run([alone], [bakery])["notes"]), "no name, no place, no title: two"
    assert two_hosts(listed_facts(bakery), at_krewe("Flour & Flower Pizza Party", "Flour & Flower Bakery")) is None, \
        "a host's own name in its own title is no other host"
    copy = listed(id="1c9f53e5", title="Flour & Flower Pizza Night", event_date="2026-12-14", start_time="5 PM", location="Krewe",
                  source_name="Krewe", source_uid="page:2026-12-14T1700:flour-flower-night-pizza")
    other = listed(id="00000001", title="Trivia", event_date="2026-12-15", start_time="7 PM", location="Krewe", source_name="Krewe",
                   source_uid="page:t")
    notes = kept_apart([bakery, copy, other, listed(id="2", status="rejected", title="Flour & Flower Pizza Night",
                                                    event_date="2026-12-14", location="Krewe", source_name="JoeTown")], {"1c9f53e5"})
    assert notes == ["kept apart: 'Flour & Flower Pizza Night' and 'Pizza night' on 2026-12-14; if they are one event, Jesse settles it"], notes
    assert len(kept_apart([bakery, copy], {"1c9f53e5", "7c530fce"})) == 1 and kept_apart([bakery, copy], set()) == [], \
        "two written since: one line; none: none"


def t_one_facebook_event_is_one():
    """The judge words a title anew on each read, so one Facebook event came back under two names that don't fit
    inside each other, and both showed: Stone Road's "Stone Road Live" and "Stone Road at The La Playette", Grey
    Face's "Fresh Skin Tattoos Fundraiser" and "Grey Face Flash Tattoos & Raffle" (2026-11-05)."""
    link = "https://www.facebook.com/events/1401297332070761/"
    show = dict(start="2026-11-07T20:30:00-06:00", end=None, place="The La Playette", source_name="Stone Road",
                source_url=link)
    seen = {"source_name": "Stone Road", "source_url": link, "source_uid": "page:2026-11-07T2030:live-road-stone",
            "trust": "official", "sure": True}
    old = listed(title="Stone Road Live", event_date="2026-11-07", start_time="8:30 PM", location="The La Playette",
                 source_name="Stone Road", source_uid=seen["source_uid"], mentions=[seen])

    r = run([item(title="Stone Road at The La Playette", **show)], [old])
    assert outcome(r, 0) == "merged" and [g["id"] for g in r["events"]] == [old["id"]], r["outcomes"]
    assert not any(n.startswith("kept apart") for n in r["notes"]), r["notes"]

    # Its link written another way is the same event.
    r = run([item(title="Stone Road at The La Playette", **dict(show, source_url=link.rstrip("/") + "?ref=newsfeed"))], [old])
    assert outcome(r, 0) == "merged", r["outcomes"]

    # A copy with no time takes the read's: Grey Face's Oct 29 copy had none, its Nov 5 read said 2 PM.
    r = run([item(title="Stone Road at The La Playette", **show)], [dict(old, start_time=None, all_day=True)])
    assert outcome(r, 0) == "merged" and r["events"][0]["row"]["start_time"] == "8:30 PM", r["events"][0]["row"]

    # Jeanne B's Tours and Jeanne B's Tours & Shoppe: one host under two spellings.
    r = run([item(title="Some Other Name", **dict(show, source_name="Stone Road & Friends"))], [old])
    assert outcome(r, 0) == "merged" and r["events"][0]["id"] == old["id"], r["outcomes"]

    # The shown copy takes it, not one taken out: Stone Road's second copy is rejected and stays so.
    gone = dict(old, id="22222222-2222-2222-2222-222222222222", status="rejected", review_reason="other",
                title="Stone Road at The La Playette", source_uid="page:2026-11-07T2030:la-playette-road-stone",
                mentions=[dict(seen, source_uid="page:2026-11-07T2030:la-playette-road-stone")])
    r = run([item(title="Stone Road Tonight", **show)], [gone, old])
    assert [g["id"] for g in r["events"]] == [old["id"]], r["events"]

    # Two reads in one run are one Event.
    r = run([item(title="Stone Road Live", **show), item(title="Stone Road at The La Playette", **show)])
    assert len(r["events"]) == 1 and outcome(r, 1) == "merged", r["outcomes"]

    # Still two: one event page's matinee and evening show,
    r = run([item(title="The Curious Incident, matinee", **dict(show, start="2026-11-07T14:00:00-06:00")),
             item(title="The Curious Incident, evening", **dict(show, start="2026-11-07T19:00:00-06:00"))])
    assert len(r["events"]) == 2, r["events"]
    # a festival's page with acts an hour apart (watch-every-place 52: Groovy Shoes took the harp ensemble's listing),
    acts = [dict(show, start="2026-11-07T17:30:00-06:00", place="Heritage Hall"), dict(show, start="2026-11-07T18:00:00-06:00", place="Tap Room")]
    r = run([item(title="Harp Ensemble", **acts[0]), item(title="Groovy Shoes", **acts[1])])
    assert len(r["events"]) == 2, r["outcomes"]
    harp = listed(title="Harp Ensemble", event_date="2026-11-07", start_time="5:30 PM", location="Heritage Hall", source_name="Stone Road",
                  source_uid="page:2026-11-07T1730:ensemble-harp", mentions=[dict(seen, source_uid="page:2026-11-07T1730:ensemble-harp")])
    r = run([item(title="Harp Ensemble", **acts[0]), item(title="Groovy Shoes", **acts[1])], [harp])
    assert outcome(r, 0) == "merged" and outcome(r, 1) == "published", r["outcomes"]
    # its other days,
    r = run([item(title="Stone Road Encore", **dict(show, start="2026-11-08T20:30:00-06:00"))], [old])
    assert r["events"][0]["id"] is None, r["events"]
    # another host's listing, which stays a question for the morning review,
    r = run([item(title="Stone Road at The La Playette", **dict(show, source_name="JoeTown"))], [old])
    assert r["events"][0]["id"] is None and any(n.startswith("kept apart") for n in r["notes"]), r["notes"]
    # and two things from one post: a post's link can carry both.
    post = "https://www.facebook.com/stoneroad/posts/1"
    seen_post = dict(seen, source_url=post)
    r = run([item(title="Stone Road at The La Playette", **dict(show, source_url=post))], [dict(old, mentions=[seen_post])])
    assert r["events"][0]["id"] is None, r["events"]


def t_read_with_no_time_keeps_the_listed_time():
    """A host's post that gives no time says nothing of its Event's time. It used to overwrite the time with all day,
    and the end with nothing: 11:30 AM read as all day (2026-11-05). Now it is a Mention only (Jesse, 2026-11-06)."""
    old = listed(title="Holiday Porch Pot Workshop", event_date="2026-11-22", start_time="11:30 AM",
                 location="Northern Hallow Winery, Foley", source_name="Holistic Flower Farm",
                 source_uid="page:2026-11-22T1130:holiday-porch-pot-workshop")
    post = item(title="Holiday Porch Pot Workshop", start="2026-11-22", end=None, all_day=True,
                place="Northern Hallow Winery, Foley", town="Foley", area="announced",
                source_name="Holistic Flower Farm", source_url="https://www.facebook.com/holistic/posts/9")
    r = run([post], [old])
    g = r["events"][0]
    assert outcome(r, 0) == "merged" and g["id"] == old["id"] and g["row"] is None, (r["outcomes"], g["row"])
    assert any(m["source_url"] == post["source_url"] and m.get("new") for m in g["mentions"]), g["mentions"]

    # A copy taken out stays out: no time read is no change to send back to Review.
    g = run([post], [dict(old, status="rejected", review_reason="other")])["events"][0]
    assert g["status"] == "rejected" and g["row"] is None, g["status"]

    # Still updates: a read that gives a time,
    g = run([dict(post, start="2026-11-22T13:00:00-06:00", all_day=False)], [old])["events"][0]
    assert g["row"]["start_time"] == "1 PM" and not g["row"]["all_day"], g["row"]
    # a listing with its own id, which speaks for itself when it drops its time,
    own = dict(old, source_uid="4168764")
    g = run([dict(post, source_uid="4168764")], [own])["events"][0]
    assert g["id"] == own["id"] and g["row"]["all_day"], g["row"]
    # and a read that makes it a run over days.
    g = run([dict(post, end="2026-11-24")], [old])["events"][0]
    assert g["id"] == old["id"] and g["row"]["all_day"] and g["row"]["end_at"], g["row"]


def t_two_hosts_no_place_asked():
    """Sal's page gave "Puzzle Mania" no place; the City listed its "Fall Adult Puzzle Competition" at Sal's the
    same day and hour (smooth-mornings 13, 2026-11-03). The names share a word: both stay, and Jesse is asked."""
    city = listed(title="Fall Adult Puzzle Competition", event_date="2026-11-22", start_time="11 AM",
                  location="Sal's Bar and Grill", source_name="City of St. Joseph", source_uid="1753692979231258")
    sals = item(title="Puzzle Mania", start="2026-11-22T11:00:00-06:00", end=None, place="",
                source_name="Sal's Bar and Grill", source_url="https://salsbarstjoe.com/event/puzzle-mania/")
    r = run([sals], [city])
    assert r["events"][0]["id"] is None and any(
        "kept apart: 'Puzzle Mania' and 'Fall Adult Puzzle Competition'" in n for n in r["notes"]), r["notes"]
    bingo = run([dict(sals, title="Bingo Night")], [city])
    assert not any(n.startswith("kept apart") for n in bingo["notes"]), "no word in common, nothing to ask"


def t_two_hosts_kept_apart():
    """No two different things at one place on one day become one: Dec 3's two Detroit Mountain Invite races (9 AM
    and 10:30 AM), two Clemens Library events one evening, two colleges' games under their own names, away games,
    and two shops' own events in one building."""
    race = dict(title="Detroit Mountain Invite", place="Detroit Mountain", area="game", interest="watch_sports", end=None,
                size="everyday")
    races = [item(start="2026-12-03T09:00:00-06:00", source_name="Cathedral High School",
                  source_url="https://www.gobound.com/mn/schools/cathedral", **race),
             item(start="2026-12-03T10:30:00-06:00", source_name="Sartell High School",
                  source_url="https://www.gobound.com/mn/schools/sartell", **race)]
    assert len(run(races)["events"]) == 2, "times that don't agree"
    library = dict(place="Clemens Library", start="2026-10-27T17:00:00-05:00", end=None, area="campus", interest=None)
    evening = [item(title="Fix-It Clinic: Halloween Edition!", source_name="CSB SJU Libraries",
                    source_url="https://my.csbsju.edu/public/events/4842668", **library),
               item(title="Spooky Halloween Diamond Dotz", source_name="CSB SJU Campus Events",
                    source_url="https://my.csbsju.edu/public/events/4523238", **library)]
    assert len(run(evening)["events"]) == 2, "one shared word is no name"
    games = [item(title="CSB Soccer vs Hamline", place="Clemens Stadium", source_name="CSB Athletics", area="campus"),
             item(title="SJU Soccer vs Hamline", place="Clemens Stadium", source_name="SJU Athletics", area="campus")]
    assert len(run(games)["events"]) == 2, "a host's own name stays in its title: two teams"
    # On a host's grounds alone (an away game's gym the registry doesn't know), only the very same name merges:
    # Apollo's "Girls JV" at Rush City (Dec 17) and Upsala at Apollo; Sartell's varsity at Brainerd and Tech at Sartell.
    away = dict(area="game", interest="watch_sports", end=None, size="everyday")
    for there, home in [(item(title="Girls JV", place="Rush City High School Main Gym", source_name="Apollo High School",
                              start="2026-12-17T17:00:00-06:00", **away),
                         item(title="Upsala Girls Basketball vs St. Cloud · JV", place="St. Cloud Apollo High School Gym",
                              source_name="Tech High School", start="2026-12-17T17:45:00-06:00", **away)),
                        (item(title="Boys Varsity", place="Brainerd High School Main Gym", source_name="Sartell High School",
                              start="2027-01-19T19:15:00-06:00", **away),
                         item(title="Tech Boys Basketball vs Sartell · Varsity", place="Sartell High School Gym, Main",
                              source_name="Tech High School", start="2027-01-19T19:00:00-06:00", **away))]:
        assert len(run([there, home])["events"]) == 2, there["title"]
    # A shared address is all its shops, but a copy there joins only an Event every copy of which it matches: JoeTown's
    # open house at 25 First Ave NW doesn't make White Peony's and W|R Home's, each at its own shop, one.
    house = dict(title="Holiday Open House", end=None, interest=None, size="everyday")
    shops = [item(place="25 First Ave NW", source_name="JoeTown", start="2026-11-07", all_day=True, **house),
             item(place="White Peony Boutique", source_name="White Peony Boutique", start="2026-11-07T09:00:00-06:00", **house),
             item(place="W|R Home Company", source_name="W|R Home Company", start="2026-11-07T08:00:00-06:00", **house)]
    assert len(run(shops)["events"]) == 2, [o for o in run(shops)["outcomes"]]


def t_one_host_two_names():
    """Sartell High School's calendar (Bound) listed "Fall Play" and its Instagram "The Crucible", each at its
    Performing Arts Center at 7 PM on Oct 29 (2026-10-29): one Event, whichever came first. Two listings with
    their own ids, two posts, a game, or another start stay two."""
    stage = dict(place="Sartell High School Performing Arts Center", source_name="Sartell High School", interest=None,
                 start="2026-10-29T19:00:00-05:00", end=None, size="everyday", area="announced")
    bound = item(title="Fall Play", source_url="https://gobound.com/direct/noncomps/h1/h", source_uid="bound:h1", **stage)
    post = item(title="The Crucible", source_url="https://www.instagram.com/p/De1v7gmE6RA/", **stage)
    r = run([bound, post])
    assert len(r["events"]) == 1 and len(r["events"][0]["mentions"]) == 2, r["outcomes"]
    as_listed = dict(location=stage["place"], source_name=stage["source_name"], event_date="2026-10-29", start_time="7 PM")
    for first, then in ((listed(title="Fall Play", source_uid="bound:h1", **as_listed), post),
                        (listed(title="The Crucible", source_uid="page:2026-10-29T1900:crucible", **as_listed), bound)):
        g = run([then], [first])["events"]
        assert len(g) == 1 and g[0]["id"] == first["id"], (first["title"], g)
    apart = [[bound, dict(bound, title="Senior Recital", source_uid="bound:h2")],
             [post, dict(post, title="Art Show Opening", source_url="https://www.instagram.com/p/other/")],
             [post, dict(bound, title="Sartell Volleyball vs Brainerd", interest="watch_sports")],
             [post, dict(bound, start="2026-10-29T19:30:00-05:00")]]
    for pair in apart:
        assert len(run(pair)["events"]) == 2, [i["title"] for i in pair]


def t_one_host_listed_twice():
    """Cathedral's Knowledge Bowl meet, Nov 10 at 4 PM, listed three times with three ids and a longer name each time
    (2026-11-05): one Event, new or already listed. Another level, start, place or word, a game, or a followers-only
    listing stays two."""
    meet = dict(place="St. Cloud Cathedral High School Commons", source_name="Cathedral High School", interest=None,
                start="2026-11-10T16:00:00-06:00", end=None, size="everyday", area="announced")
    one, two, three = (item(title=t, source_uid=f"bound:h{n}", source_url=f"https://gobound.com/direct/comps/h{n}/show", **meet)
                       for n, t in enumerate(("Cathedral Knowledge Bowl Meet", "Cathedral Knowledge Bowl",
                                              "St. Cloud Cathedral Knowledge Bowl Meet")))
    r = run([one, two, three])
    assert len(r["events"]) == 1 and len(r["events"][0]["mentions"]) == 3, r["outcomes"]
    kept = listed(title="Cathedral Knowledge Bowl Meet", source_uid="bound:h0", location=meet["place"],
                  source_name=meet["source_name"], event_date="2026-11-10", start_time="4 PM",
                  mentions=[{"source_name": meet["source_name"], "source_url": one["source_url"], "source_uid": "bound:h0",
                             "trust": "official", "sure": True}])
    g = run([two], [kept])["events"]
    assert len(g) == 1 and g[0]["id"] == kept["id"], g
    for other in (dict(two, title="Knowledge Bowl Meet · JV"), dict(two, start="2026-11-10T17:00:00-06:00"),
                  dict(two, place="Sartell High School Commons"), dict(two, title="Cathedral Science Bowl Meet"),
                  dict(two, title="Cathedral Knowledge Bowl vs Sartell", interest="watch_sports")):
        assert len(run([one, other])["events"]) == 2, other["title"]
    hidden = dict(followers_only=True, activity_team="sartell", activity_name="Wrestling")
    assert len(run([dict(one, **hidden), dict(two, **hidden)])["events"]) == 2, "a school's meets look alike and aren't"
    # Kennedy's calendar listed its Jan 27 night twice, 4 to 5:30 PM, as "Middle School Information Night" and "Kennedy
    # Middle Level Information Night", and both showed (BP app Town data loop, ledger row 985): the middle level is the
    # middle school. Another school's night at that hour stays its own.
    night = dict(place="Kennedy Community School", source_name="Kennedy Community School", interest=None, size="everyday",
                 area="announced", start="2027-01-27T16:00:00-06:00", end="2027-01-27T17:30:00-06:00",
                 source_url="https://kennedy.isd742.org/calendar?cal_date=2027-01-01")
    mid, level = (item(title=t, source_uid=f"{n}_2027-01-27T22:00:00Z_2027-01-27T23:30:00Z", **night) for n, t in (
        (1005319, "Kennedy Middle Level Information Night"), (1035315, "Middle School Information Night")))
    assert len(run([mid, level])["events"]) == 1, "the middle level is the middle school"
    assert len(run([mid, dict(level, title="Elementary Information Night")])["events"]) == 2, "another school's night"


def t_one_meet_under_three_bound_ids():
    """Apollo's Knowledge Bowl meet on Jan 23, which Bound listed as "Knowledge Bowl Meet" at 9 AM, "Apollo Meet" at
    8:30 AM and "TBD Knowledge Bowl vs North Branch" with no time, each under its own id: two showed in the Town feed
    (BP app Town data loop, ledger row 192). One Event, new or already listed, and the listed one keeps its title and
    time. Another activity, place or day, an hour apart, a game or a followers-only listing stays two."""
    meet = dict(place="St. Cloud Apollo High School", source_name="Apollo High School", interest=None, end=None,
                size="everyday", area="announced", activity_team="apollo", activity_name="Knowledge Bowl")
    kb, apollo, tbd = (item(title=t, start=s, all_day=s == "2026-11-10", source_uid=f"bound:h{n}",
                            source_url=f"https://gobound.com/direct/comps/h{n}/show", **meet)
                       for n, (t, s) in enumerate((("Knowledge Bowl Meet", "2026-11-10T09:00:00-06:00"),
                                                  ("Apollo Meet", "2026-11-10T08:30:00-06:00"),
                                                  ("TBD Knowledge Bowl vs North Branch", "2026-11-10"))))
    r = run([kb, apollo, tbd])
    assert len(r["events"]) == 1 and len(r["events"][0]["mentions"]) == 3, r["outcomes"]
    kept = listed(title="Knowledge Bowl Meet", source_uid="bound:h0", location=meet["place"], source_name=meet["source_name"],
                  event_date="2026-11-10", start_time="9 AM", activity_team="apollo", activity_name="Knowledge Bowl",
                  mentions=[{"source_name": meet["source_name"], "source_url": kb["source_url"], "source_uid": "bound:h0",
                             "trust": "official", "sure": True}])
    g = run([apollo, tbd], [kept])["events"]
    assert len(g) == 1 and g[0]["id"] == kept["id"], g
    row = g[0]["row"]  # None: Mentions only, the listed row as it is
    assert row is None or (row["title"], row["start_time"]) == ("Knowledge Bowl Meet", "9 AM"), row
    for other in (dict(apollo, activity_name="Speech"), dict(apollo, start="2026-11-10T08:00:00-06:00"),
                  dict(apollo, place="Sartell High School"), dict(apollo, start="2026-11-11T09:00:00-06:00"),
                  dict(apollo, followers_only=True), dict(apollo, title="Apollo Knowledge Bowl vs Sartell", interest="watch_sports")):
        assert len(run([kb, other])["events"]) == 2, other


def t_a_section_meet_listed_again():
    """Bound listed four section meets again on Dec 29 and 30, each under a new id, a new title and no time, and a
    follower of the school got both cards (BP app watch-every-place 89). Each pair is one Event, new or listed, and the
    listed one keeps its title and time, also once its own id has left Bound: not cancelled, and no second card, a copy
    already taken out by hand included."""
    def meet(uid, title, day, at=None, **kw):
        return item(title=title, start=f"{day}T{at}:00-06:00" if at else day, all_day=not at, end=None, interest="watch_sports",
                    size="everyday", area="game", blurb=None, followers_only=True, source_uid=f"bound:{uid}",
                    source_url=f"https://gobound.com/direct/comps/{uid}/show", **kw)
    def card(it, **kw):
        at = None if it["all_day"] else datetime.fromisoformat(it["start"])
        return listed(title=it["title"], event_date=it["start"][:10], all_day=not at, location=it["place"], source_name=it["source_name"],
                      start_time=at and f"{at:%I:%M %p}".lstrip("0").replace(":00", ""), source_uid=it["source_uid"], followers_only=True,
                      activity_team=it["activity_team"], activity_name=it["activity_name"],
                      mentions=[{k: it[k] for k in ("source_name", "source_url", "source_uid", "trust", "sure")}], **kw)
    sartell, tech, apollo = (dict(source_name=f"{n} High School", activity_team=n.lower(), activity_name=a) for n, a in (
        ("Sartell", "Dance"), ("Tech", "Gymnastics, Girls"), ("Apollo", "Swimming and Diving, Boys")))
    gym, pool = "St. Cloud Tech High School Gym", "Brainerd High School Pool"
    swim, dive = "Section 8AA Boys Swimming and Diving", "Section 8AA Boys Swim and Dive"
    pairs = [(meet("a1", "Section 4AA Dance Meet", "2027-02-06", "13:00", place="Sartell High School Gym, Main", **sartell),
              meet("a2", "Dance: Section 4AA", "2027-02-06", place="Sartell High School", **sartell)),
             (meet("b1", "Section 8AA Gymnastics Meet", "2027-02-19", "18:30", place=gym, **tech),
              meet("b2", "Section 8AA Gymnastics Championship", "2027-02-19", place=gym, **tech)),
             (meet("c1", swim, "2027-02-26", "16:30", place=pool, **apollo), meet("c2", dive, "2027-02-26", place=pool, **apollo)),
             (meet("d1", swim, "2027-02-27", "10:00", place=pool, **apollo), meet("d2", dive, "2027-02-27", place=pool, **apollo))]
    r = run([it for pair in pairs for it in pair])
    assert len(r["events"]) == 4 and all(len(g["mentions"]) == 2 for g in r["events"]), r["outcomes"]
    for old, new in pairs:
        kept, out_by_hand = card(old, id="k"), card(new, id="x", status="rejected", review_reason="other")
        schedule = {"kind": "schedule", "uid_prefix": "bound:", "sources": [old["source_name"]], "from": "2026-12-31", "through": "2027-05-31"}
        for read, existing in (([old, new], [kept]), ([new], [kept]), ([new], [kept, out_by_hand])):
            r = run([*read, schedule], existing)
            assert [g["id"] for g in r["events"]] == ["k"] and not r["cancelled"], (new["title"], r["outcomes"], r["cancelled"])
            row = r["events"][0]["row"]  # None: a Mention only, the listed row as it is
            assert row is None or (row["title"], row["all_day"]) == (old["title"], False), row
    # Each stays its own: the school's JV, its girls, another routine or part of the section, another class, gym, school or
    # activity, a meet for everyone, and two with a time or two with none.
    timed, bare = pairs[2]
    quad = meet("q1", "Sartell Wrestling Quad", "2027-02-06", "10:00", place="Sartell High School", **dict(sartell, activity_name="Wrestling"))
    for one, other in ((timed, dict(bare, title=f"{dive} · JV")), (quad, dict(quad, title="Sartell Wrestling Quad · JV", start="2027-02-06", all_day=True)),
                       (quad, dict(quad, title="Sartell Girls Wrestling Quad", start="2027-02-06", all_day=True)),
                       (quad, dict(quad, title="Sartell Wrestling Invite", start="2027-02-06", all_day=True)),
                       (timed, dict(bare, title="Section 8AA Girls Swim and Dive", activity_name="Swimming and Diving, Girls")),
                       (dict(timed, title="Section 5A Boys Swim & Dive: Diving"), dict(bare, title="Section 5A Boys Swim & Dive: Swim Finals")),
                       (timed, dict(bare, title="Section 5A Boys Swim and Dive")),
                       (timed, dict(bare, place=gym)), (timed, dict(bare, source_name="Tech High School", activity_team="tech")),
                       (timed, dict(bare, activity_name="Speech")), (timed, dict(bare, followers_only=False)),
                       (timed, dict(bare, start="2027-02-26T17:00:00-06:00", all_day=False)), (dict(timed, start="2027-02-26", all_day=True), bare)):
        r = run([one, dict(other, source_uid="bound:z9", source_url="https://gobound.com/direct/comps/z9/show")])
        assert len(r["events"]) == 2, (one["title"], other["title"], other["start"], r["outcomes"])
    choir = [meet(f"s{h}", "Choir Concert", "2027-03-04", f"{h}:00", place="Sartell High School", **dict(sartell, activity_name="Choir")) for h in (18, 19)]
    assert len(run(choir)["events"]) == 2, "a choir's 6 PM and 7 PM concerts"


def t_one_school_meet_from_league_and_own_calendar():
    """Cathedral's Bound calendar listed "Granite City Hockey Showcase" at 10 AM and the league "Granite City Showcase:
    Boys Hockey" at 9 AM on Dec 30, both for Cathedral's followers, and a Cathedral follower got two cards (BP app
    town-feed 95). One Event, new or already listed. The school's JV copy, the girls', another school's, another day,
    two hours apart, or the school's copy for everyone stays apart."""
    at = dict(place="Municipal Athletic Complex", town="St. Cloud", source_name="Cathedral High School", end=None,
              interest="watch_sports", size="everyday", area="game", blurb=None, followers_only=True, activity_team="cathedral")
    own = item(title="Granite City Hockey Showcase", start="2026-11-12T10:00:00-06:00", activity_name="Hockey, Boys",
               source_uid="bound:h0", source_url="https://gobound.com/direct/comps/h0/show", **at)
    meet = item(title="Granite City Showcase: Boys Hockey", start="2026-11-12T09:00:00-06:00", activity_name="Boys Hockey",
                source_uid="mshsl:meet:hockey:2026-11-12:municipal athletic complex", meet_teams=["sauk-rapids-rice", "cathedral"],
                source_url="https://www.mshsl.org/group/535/full-schedule", **at)
    r = run([own, meet])
    assert len(r["events"]) == 1 and len(r["events"][0]["mentions"]) == 2, r["outcomes"]
    assert r["events"][0]["row"]["followers_only"] is True, "still the school's followers'"
    assert r["events"][0]["row"]["meet_teams"] == ["cathedral", "sauk-rapids-rice"], "and Sauk Rapids-Rice's, from the league"
    for both in ([own, meet], [meet, own]):
        assert run(both)["events"][0]["row"]["activity_name"] == "Hockey, Boys", "the school's own name for its team"
    kept = listed(title=own["title"], source_uid="bound:h0", location="Municipal Athletic Complex, St. Cloud",
                  source_name=at["source_name"], event_date="2026-11-12", start_time="10 AM", followers_only=True,
                  activity_team="cathedral", activity_name="Hockey, Boys",
                  mentions=[{"source_name": at["source_name"], "source_url": own["source_url"], "source_uid": "bound:h0",
                             "trust": "official", "sure": True}])
    g = run([meet], [kept])["events"]
    assert len(g) == 1 and g[0]["id"] == kept["id"], g
    sent = payloads({"events": g, "news": []})["p_events"][0]
    assert "activity_name" not in sent, "the league's name for it changes nothing"
    assert sent["meet_teams"] == ["cathedral", "sauk-rapids-rice"], "its schools land on the listed row"
    part = run([dict(meet, meet_teams=["cathedral"])], [dict(kept, meet_teams=["cathedral", "sauk-rapids-rice"])])["events"]
    assert "meet_teams" not in (payloads({"events": part, "news": []})["p_events"] or [{}])[0], "a part read drops no school"
    # The league's copy under another school, the host's, already a Mention of the row kept (the Quad at Eden
    # Valley-Watkins, kept as Apollo's own): its schools still land, on a row waiting for its check too, and nothing
    # else is written.
    evw = dict(meet, source_name="Eden Valley-Watkins High School", activity_team="eden-valley-watkins")
    quad = dict(kept, mentions=kept["mentions"] + [{"source_name": evw["source_name"], "source_url": meet["source_url"],
                                                    "source_uid": meet["source_uid"], "trust": "official", "sure": True}])
    for status, sent in (("approved", {"meet_teams": ["cathedral", "sauk-rapids-rice"]}),
                         ("pending", {"meet_teams": ["cathedral", "sauk-rapids-rice"]})):
        r = run([evw], [dict(quad, status=status)])
        assert r["outcomes"][0][0] == "merged", r["outcomes"]
        got = payloads(r)
        assert got["p_events"] == [{"plan": writer_wins.PLAN, "source_name": at["source_name"], "source_uid": "bound:h0", **sent}], got
        assert got["p_upgrades"] == [], got
    assert payloads(run([evw], [dict(quad, meet_teams=["cathedral", "sauk-rapids-rice"])]))["p_events"] == [], "known: nothing"
    for other in (dict(own, title="Granite City Hockey Showcase · JV"), dict(own, activity_name="Hockey, Girls"),
                  dict(own, title="Granite City Girls Hockey Showcase", activity_name="Hockey"),
                  dict(own, source_name="Sauk Rapids-Rice High School"), dict(own, start="2026-11-13T10:00:00-06:00"),
                  dict(own, start="2026-11-12T11:30:00-06:00"), dict(own, followers_only=False)):
        assert len(run([other, meet])["events"]) == 2, other


def t_moved_meet_from_another_school():
    """Apollo's JV swim meet with Willmar, listed in October at Apollo's pool at 6 PM, moved to Tech's pool, and Bound
    lists it under one id on every school in it. read_events.one_each keeps the venue school's copy, Tech's: the row
    takes its pool, start and teams (BP app game-card 19; three of Apollo's meets kept their old pool and no teams).
    Another school's copy under its own id stays a Mention."""
    old = listed(title="Boys Swim vs Willmar · JV", event_date="2026-11-12", start_time="6 PM",
                 location="St. Cloud Apollo High School Pool", source_name="Apollo High School",
                 source_uid="bound:h0", followers_only=True)
    tech = item(title="Boys Swim vs Willmar · JV", start="2026-11-12T17:00:00-06:00", end=None,
                place="St. Cloud Tech High School B107 - Pool", town="St. Cloud", area="game",
                source_name="Tech High School", source_url="https://gobound.com/direct/comps/h0/show",
                source_uid="bound:h0", interest="watch_sports", size="everyday", followers_only=True,
                game={"sport": "Boys Swim · JV", "teams": ["St. Cloud-ROCORI", "Willmar"]})
    g = run([tech], [old])["events"]
    assert len(g) == 1 and g[0]["id"] == old["id"], g
    assert (g[0]["row"]["location"], g[0]["row"]["start_time"], g[0]["row"]["team_names"]) == (
        "St. Cloud Tech High School B107, Pool", "5 PM", ["St. Cloud-ROCORI", "Willmar"]), g[0]["row"]
    own = run([dict(tech, source_uid="bound:h9")], [dict(old, start_time="5 PM")])["events"]
    assert len(own) == 1 and own[0]["row"] is None, "another id from another school is a Mention"


def t_a_move_needs_its_own_words():
    """The Magic of Motown (Dec 12, BP app backlog 52): a re-read of Moxie Events' Facebook event put it in the Great Hall,
    which shares Saint John's address with Humphrey, while the host's own words say Humphrey. It stays, and a [check] line
    names both places and the source. A move the host's words name lands, and so does one by the place's own host."""
    link = "https://www.facebook.com/events/1382973853614119/"
    old = listed(title="The Magic of Motown", event_date="2027-02-13", start_time="7:30 PM",
                 location="Humphrey Auditorium, Collegeville", source_name="Moxie Events", source_uid="fb:1382973853614119",
                 source_url=link)
    fb = item(title="The Magic of Motown", start="2027-02-13T19:30:00-06:00", end=None, place="Great Hall", town="Collegeville",
              area="campus", source_name="Moxie Events", source_url=link, source_uid="fb:1382973853614119", interest=None,
              words="The Magic of Motown is coming to the Stephen B. Humphrey Auditorium at St John's University in "
                    "Collegeville, MN on February 13th!")
    r = run([fb], [old])
    assert r["events"][0]["row"]["location"] == "Humphrey Auditorium, Collegeville", r["events"][0]["row"]
    (eid, line, moved_to), = r["checks"]
    assert eid == old["id"] and moved_to.startswith("Great Hall") and "Humphrey Auditorium" in line and "Moxie Events" in line, line
    assert re.match(r"(.+) \((\d{4}-\d\d-\d\d)\): (.+)$", line), "a [check] line the feed judge reads"
    moved = run([dict(fb, words="Moved! The Magic of Motown is now in the Great Hall at Saint John's.")], [old])
    assert moved["events"][0]["row"]["location"].startswith("Great Hall") and not moved["checks"], moved["events"][0]["row"]
    assert run([dict(fb, words=None)], [old])["events"][0]["row"]["location"].startswith("Great Hall"), "no words read: it speaks for itself"
    host = run([dict(fb, source_name="SJU")], [dict(old, source_name="SJU")])
    assert host["events"][0]["row"]["location"].startswith("Great Hall") and not host["checks"], "its own host moves it"


def t_one_bound_game_one_event():
    """ROCORI and Sartell's B-squad game on Dec 11 is one Bound id on both schools' calendars. Listed from ROCORI's at
    ROCORI High School Gym, then read from Sartell's at Cold Spring Elementary under another title: one Event, at the
    new place (BP app come-back 07; it made a second row, and ROCORI's copy kept the old gym). Of two copies already
    listed, the one showing takes the read: a copy taken out stays out, and one called off isn't brought back."""
    rocori = listed(id="r", title="Boys Basketball vs Sartell · B-squad", event_date="2026-12-11", start_time="6 PM",
                    location="ROCORI High School Gym", source_name="ROCORI High School", source_uid="bound:h1",
                    followers_only=True)
    sartell = item(title="Boys Basketball vs ROCORI · B-squad", start="2026-12-11T18:00:00-06:00", end=None,
                   place="Cold Spring Elementary CSE Gym", town="Cold Spring", area="game", source_name="Sartell High School",
                   source_url="https://gobound.com/direct/comps/h1/show", source_uid="bound:h1", interest="watch_sports",
                   size="everyday", followers_only=True, game={"sport": "Boys Basketball · B-squad", "teams": ["ROCORI", "Sartell"]})
    g = run([sartell], [rocori])["events"]
    assert len(g) == 1 and g[0]["id"] == "r", g
    assert (g[0]["row"]["location"], g[0]["row"]["source_name"]) == ("Cold Spring Elementary CSE Gym", "ROCORI High School"), g[0]["row"]
    shown = dict(rocori, id="s", source_name="Sartell High School")
    for out in (dict(status="rejected", review_reason="duplicate"), dict(cancelled_at="2026-11-04T12:00:00+00:00")):
        for school in ("Sartell High School", "ROCORI High School"):
            r = run([dict(sartell, source_name=school)], [dict(rocori, **out), shown])
            assert [e["id"] for e in r["events"]] == ["s"], (out, school, r["events"])
            assert r["events"][0]["row"]["location"] == "Cold Spring Elementary CSE Gym", r["events"][0]["row"]
            assert not r["restored"] and not r["cancelled"], (out, school)


COPIES = Path(__file__).resolve().parents[1] / "evals" / "copies" / "copies.json"


def copy_item(row):
    """A copy's live row as the judged item it came from: its place line's town split off ("Neighbors, Albertville")."""
    place, _, town = (row["location"] or "").rpartition(", ")
    if place_key(town) not in TOWN_KEYS:
        place, town = row["location"] or "", "St. Joseph"
    at = None if row["all_day"] else parse_clock(row["start_time"])
    start = row["event_date"] if at is None else \
        datetime.combine(date.fromisoformat(row["event_date"]), at).replace(tzinfo=LOCAL).isoformat()
    return item(title=row["title"], start=start, end=None, all_day=at is None, place=place, town=town, area="announced",
                source_name=row["source_name"], source_url=row["source_url"], interest=None, size="everyday",
                source_uid=row["source_uid"] if real_uid(row["source_uid"]) else "",
                trust="secondhand" if row["trust"] == "squishy" else "official")


def t_real_copies():
    """Every copy taken out of the Town feed from Oct 17 to Nov 3 (sources/evals/copies, BP app watch-every-place 15),
    replayed morning by morning as it was written: each Event's later copies are merged, or named under "Maybe the
    same" for the morning's review when their names differ; each News's later copies are repeats."""
    fx = json.loads(COPIES.read_text())
    missed = []
    for g in fx["events"]:
        rows, shown = [], 0
        for _, batch in groupby(g["rows"], key=lambda r: r["created_at"][:13]):  # one run writes within the hour
            batch = list(batch)
            r = plan([copy_item(x) for x in batch], list(rows), date.fromisoformat(batch[0]["created_at"][:10]), INTERESTS)
            for x, (kind, why) in zip(batch, r["outcomes"]):
                assert kind in ("published", "merged"), (g["name"], x["title"], kind, why)
                if kind == "published":
                    asked = f"kept apart: {tidy_title(x['title'], x['source_name'])!r} and "
                    shown += not any(n.startswith(asked) for n in r["notes"])
                    rows.append(listed(**{k: x[k] for k in ("id", "title", "event_date", "start_time", "all_day",
                                                            "location", "source_name", "source_uid")},
                                       shows_from=None, mentions=[{"source_name": x["source_name"], "source_url": x["source_url"],
                                                                   "source_uid": x["source_uid"], "trust": x["trust"], "sure": True}]))
        if shown != 1:
            missed.append(f"{g['name']}: {shown} shown")
    for g in fx["news"]:
        recent, shown = [], 0
        for x in g["rows"]:
            at = datetime.fromisoformat(x["created_at"])
            recent = [n for n in recent if at - n["at"] <= timedelta(7)]  # the Town feed's week
            it = item(kind="news", title=x["title"], source_name=x["source_name"], source_url=x["source_url"],
                      start=None, end=None, place="", interest=None, category="business",
                      trust="official" if x["tier"] == 1 else "secondhand")
            r = plan([it], [], at.date(), INTERESTS, recent_news=list(recent))
            if r["outcomes"][0][0] == "news":
                shown += 1
                recent.append({**r["news"][0], "status": "published", "created_at": x["created_at"], "at": at})
        if shown != 1 and not g.get("known_miss"):
            missed.append(f"{g['name']}: {shown} shown")
    assert not missed, missed


def t_facebook_event_read_again():
    """BP app watch-every-place 24 (Jesse, 2026-11-14: "check for updates on events and changes in discription"): a host's
    Facebook event, one start this read, is known by its number, so a new day moves its Event instead of adding a second;
    a page with a matinee and an evening show keeps an id per show; its listing's fingerprint rides on the row; a
    cancelled event marks only the Event its host listed there."""
    link = "https://www.facebook.com/events/1107906461871802/"
    wreath = dict(title="Winter Wreath Class", start="2026-12-03T18:00:00-06:00", end=None, place="Sunny Mary Meadow",
                  source_name="Sunny Mary Meadow", source_url=link, source_words="aaaa.cccc")
    r = run([item(**wreath)])
    row = r["events"][0]["row"]
    assert row["source_uid"] == "fb:1107906461871802" and row["source_words"] == "aaaa.cccc", row
    assert run([item()])["events"][0]["row"]["source_words"] is None, "a read with no listing has none"

    two = run([item(**wreath), item(**dict(wreath, start="2026-12-03T10:00:00-06:00"))])
    assert sorted(g["row"]["source_uid"][:5] for g in two["events"]) == ["page:", "page:"], two["events"]

    seen = {"source_name": "Sunny Mary Meadow", "source_url": link, "source_uid": "fb:1107906461871802",
            "trust": "official", "sure": True}
    old = listed(title="Winter Wreath Class", event_date="2026-12-03", start_time="6 PM", location="Sunny Mary Meadow",
                 source_name="Sunny Mary Meadow", source_uid="fb:1107906461871802", mentions=[seen])
    moved = run([item(**dict(wreath, start="2026-12-05T10:00:00-06:00"))], [old])
    g = moved["events"][0]
    assert [x["id"] for x in moved["events"]] == [old["id"]] and g["row"]["event_date"] == "2026-12-05" \
        and g["row"]["start_time"] == "10 AM" and g["row"]["source_uid"] == old["source_uid"], (moved["outcomes"], g["row"])

    # A co-host's copy of it (the search's organizer, a co-host's tab) is a Mention, read alone or beside the host's,
    # never a second row (the 2026-11-14 review); a moved one from the host still moves the Event.
    cohost = item(**dict(wreath, source_name="Visit Joetown"))
    r = run([cohost], [old])
    assert [x["id"] for x in r["events"]] == [old["id"]] and r["events"][0]["row"] is None, (r["outcomes"], r["events"])
    r = run([cohost, item(**dict(wreath, start="2026-12-05T10:00:00-06:00"))], [dict(old, mentions=[seen, dict(seen, source_name="Visit Joetown")])])
    rows = payloads(r)["p_events"]
    assert [(x["source_name"], x["source_uid"], x["event_date"]) for x in rows] == \
        [("Sunny Mary Meadow", "fb:1107906461871802", "2026-12-05")], rows
    # The host's own calendar listing stays the Event; its Facebook copy at the same start is a Mention.
    cal = listed(title="Winter Wreath Class", event_date="2026-12-03", start_time="6 PM", location="Sunny Mary Meadow",
                 source_name="Sunny Mary Meadow", source_uid="smm-77",
                 mentions=[{"source_name": "Sunny Mary Meadow", "source_url": "https://sunnymary.example/cal",
                            "source_uid": "smm-77", "trust": "official", "sure": True}])
    r = run([item(**wreath)], [cal])
    assert [x["id"] for x in r["events"]] == [cal["id"]] and r["events"][0]["row"] is None, (r["outcomes"], r["events"])

    off = {"kind": "cancelled", "source_name": "Sunny Mary Meadow", "source_url": link}
    r = run([off], [old])
    assert outcome(r, 0) == "cancelled" and [o["id"] for o in r["cancelled"]] == [old["id"]], r
    assert payloads(r)["p_cancelled"] == [old["id"]] and not r["events"], payloads(r)
    assert not run([dict(off, source_name="Visit Joetown")], [old])["cancelled"], "another host's listing of it decides nothing"
    assert not run([off], [dict(old, cancelled_at="2026-12-01T10:00:00Z")])["cancelled"], "called off once"
    assert outcome(run([dict(off, source_url="https://www.facebook.com/salsbar/posts/1")]), 0) == "cancelled"


def t_a_title_names_its_own_day():
    sun, sat = date(2026, 11, 22), date(2026, 11, 21)
    assert own_day("Saturday Evening Mass", sun) == "Sunday Mass"
    assert own_day("Saturday Evening Mass", sat) == "Saturday Evening Mass"
    assert own_day("Friday Social", date(2026, 11, 20)) == "Friday Social"
    assert own_day("Black Friday Sale", sat) == "Black Friday Sale" and own_day("Shop Small Saturday", sun) == "Shop Small Saturday"
    assert own_day("Weekday Mass", sun) == "Weekday Mass"


def t_news_repeats_an_event():
    """BP app watch-every-place 35: Mission Nutrition's Facebook page, read daily, made the Event "Mission Nutrition
    Birthday Day" (Nov 19) on Nov 15, and that evening the News "Scratch-Off Week" ("Birthday celebration, Nov 16 to
    22") from the same page. A News from the Event's place, in its days, telling the same thing is not written, with or
    without the model (history), and whether the Event is listed already or comes in this same read."""
    today = date(2026, 11, 15)
    mission = dict(kind="news", category="business", source_name="Mission Nutrition", all_day=True,
                   source_url="https://www.facebook.com/MissionNutritionStJoe/posts/pfbid0g9oaCtkC932")
    birthday = {"title": "Mission Nutrition Birthday Day", "description": "Paula's birthday at Mission Nutrition.",
                "event_date": "2026-11-19", "end_at": None, "source_name": "Mission Nutrition",
                "place_entry_id": where(None, "Mission Nutrition"), "status": "approved"}
    news = [item(title="Scratch-Off Week", blurb="Birthday celebration, Nov 16 to 22", start="2026-11-16",
                 end="2026-11-22", **mission),
            item(title="New weekly specials", blurb="A different deal each weekday, Monday to Friday", start=None, end=None,
                 **dict(mission, source_url="https://www.facebook.com/MissionNutritionStJoe/posts/pfbid02oJh6")),
            item(title="Birthday sale", blurb="Our birthday week, Nov 16 to 22", start="2026-11-16", end="2026-11-22",
                 **dict(mission, source_name="Kay's Kitchen", source_url="https://www.facebook.com/kays/posts/1")),
            item(title="Birthday party", blurb="Our birthday, Dec 5", start="2026-12-05", end="2026-12-05",
                 **dict(mission, source_url="https://www.facebook.com/MissionNutritionStJoe/posts/pfbid0dec"))]
    # The words only put the pair to the model (review fix, 2026-11-20): a News that adds facts to its Event is news.
    for history in ([birthday], None):  # listed already; or read this same evening, with no history read
        items = news if history else [item(title="Mission Nutrition Birthday Day", start="2026-11-19", all_day=True,
                                           end=None, place="Mission Nutrition", source_name="Mission Nutrition",
                                           source_url=mission["source_url"], blurb="Paula's birthday.")] + news
        r = plan(items, [], today, INTERESTS, history=history)
        asks = {n["title"]: c for n, c in r["ask"]}
        assert asks["Scratch-Off Week"][0]["title"] == "Mission Nutrition Birthday Day", (history, r["ask"])
        assert history or set(asks) == {"Scratch-Off Week"}, "another place's, or another day's, is not put to the words"
        assert [outcome(r, i) for i in range(len(items))][-4:] == ["news"] * 4, "not asked, it goes up"
        said = {repeat_key(n): (c[0] if n["title"] == "Scratch-Off Week" else None) for n, c in r["ask"]}
        r = plan(items, [], today, INTERESTS, history=history, asked=said)
        got = [outcome(r, i) for i in range(len(r["outcomes"]))][-4:]
        assert got == ["repeat", "news", "news", "news"], (history, r["outcomes"])
        assert "Mission Nutrition Birthday Day" in r["outcomes"][-4][1], r["outcomes"][-4]
        assert all(n["title"] != "Scratch-Off Week" for n in r["news"]), r["news"]
    # News of a change to the Event is news, never put to the words: road closures for the Tree Lighting.
    lighting = dict(birthday, title="Tree Lighting", event_date="2026-11-21")
    for blurb in ("Road closures on Minnesota St from 4 PM", "Sold out", "Rain date Nov 22", "New time: 6 PM",
                  "Parking at the school lot"):
        r = plan([item(title="Tree Lighting", blurb=blurb, start="2026-11-21", end="2026-11-21", **mission)], [], today,
                 INTERESTS)
        assert not r["ask"] and outcome(r, 0) == "news", (blurb, r["ask"])
    # Review fix 8: an Event ending today is still on; one Event's end reads the same from a row or from this read.
    told_n = lambda title, day: {"title": title, "blurb": None, "starts_at": f"{day}T00:00:00-06:00", "ends_on": day,
                                 "source_name": "Mission Nutrition", "place_entry_id": where(None, "Mission Nutrition")}
    assert event_told(told_n("Birthday Day sale", "2026-11-15"), [dict(birthday, event_date="2026-11-15")], today), \
        "an Event ending today is still on"
    run_ = dict(birthday, event_date="2026-11-16", end_at="2026-11-19T00:00:00-06:00")  # Nov 16 to 18, as event_of writes it
    late = told_n("Birthday Day treats", "2026-11-19")
    read = events_read([item(title="Mission Nutrition Birthday Day", start="2026-11-16", end="2026-11-18", all_day=True,
                             place="Mission Nutrition", source_name="Mission Nutrition", source_url=mission["source_url"])],
                       TOWNS[DEFAULT])
    assert not event_told(late, [run_], today) and not event_told(late, read, today) \
        and event_told(told_n("Birthday Day treats", "2026-11-18"), read, today), \
        "a run ends on its last day, read from a row (end_at the midnight after) or from this read"
    # The dry run over Nov 13 to 20 (BP app watch-every-place assets/35-dry-run): what is not a repeat. An undated post
    # sharing a word ("Soft pink" and Nov 20's "Pink Friday"), a result posted the day of its game, and News that the
    # Event changed are told by the model or go up.
    peony = dict(mission, end=None, source_name="White Peony Boutique", source_url="https://www.instagram.com/p/DfPJ/", start=None)
    sju = dict(mission, end=None, source_name="SJU Athletic Activities", source_url="https://gojohnnies.com/news/1", start=None)
    church = dict(mission, end=None, source_name="Church of Saint Joseph", source_url="https://churchstjoseph.org/news/1", start=None)
    host = lambda name, **kw: dict(birthday, source_name=name, place_entry_id=where(None, name), **kw)
    history = [host("White Peony Boutique", title="Pink Friday", event_date="2026-11-20"),
               host("SJU Athletic Activities", title="SJU Soccer vs MSOE: NCAA Regional", event_date="2026-11-15"),
               host("Church of Saint Joseph", title="Our Loss Our Gain", event_date="2026-11-19")]
    r = plan([item(title="Holiday Satin Pajama Sets", blurb="Soft pink, wreath or cocktail print", **peony),
              item(title="Johnnies soccer falls 1-0 to MSOE", blurb="Ends the season in the NCAA Regional", **sju),
              item(title="Our Loss Our Gain cancelled Nov 19", blurb=None, **church)],
             [], today, INTERESTS, history=history)
    assert [outcome(r, i) for i in range(3)] == ["news"] * 3, r["outcomes"]




def t_another_hosts_facebook_event_is_asked():
    """W|R Home's Facebook event "Black Friday Event with White Peony" (no place, 5 AM) was White Peony's own Black
    Friday at 5 AM; both went live and were taken out by hand (BP app watch-every-place 42, 2026-11-22). Now the model
    is asked, its yes makes the copy the listed one's Mention, and its null, or no answer, leaves both."""
    peony = listed(title="Black Friday", event_date="2026-11-27", start_time="5 AM", location="White Peony Boutique",
                   source_name="White Peony Boutique", source_uid="page:2026-11-27T0500:black-friday")
    wr = item(title="Black Friday Event with White Peony", start="2026-11-27T05:00:00-06:00", end=None, place="",
              source_name="WR Home & Clothing Co.", source_url="https://www.facebook.com/events/1652320912939132/",
              blurb="A shop-local Black Friday sale with White Peony and WR Home & Clothing Co.")
    r = run([wr], [peony])
    assert outcome(r, 0) == "published" and [(row["title"], [c["id"] for c in cands]) for row, cands in r["ask_events"]] \
        == [("Black Friday Event with White Peony", [peony["id"]])], r["ask_events"]
    key = event_key(r["ask_events"][0][0])
    said = plan([wr], [peony], TODAY, INTERESTS, asked_events={key: peony["id"]})
    assert said["outcomes"][0] == ("merged", "into 'Black Friday' 2026-11-27 (already listed) (the model says)") \
        and not said["ask_events"] and [g["id"] for g in said["events"]] == [peony["id"]], said["outcomes"]
    no = plan([wr], [peony], TODAY, INTERESTS, asked_events={key: None})
    assert outcome(no, 0) == "published" and not no["ask_events"], no["outcomes"]
    gone = plan([wr], [dict(peony, status="rejected", review_reason="other")], TODAY, INTERESTS)
    assert not gone["ask_events"], "an Event taken out is never what a new one joins"


def t_same_event_asked_only_when_it_may_be():
    """Asked: a title the other's host ("Great River Chorale" from the WinterWalk's page at the chorale's own 7:30 PM
    concert), one host's two at one start (Sunny Mary Meadow's Facebook "Thanksgiving Centerpiece Class" and its site's
    "Workshop"), and two hosts' alike titles at one start in two places (the music department's "Sing the Season" at the
    Abbey Church, the campus calendar's "All College Choir" in the Great Hall). Not asked: one source's own two ids (the
    Church of Saint Joseph's Mass and Children's Liturgy at 10 AM), another start, another level (JV and varsity), a
    game, or two hosts' titles with no word in common."""
    def asked(new, old):
        return bool(run([new], [old])["ask_events"])
    chorale = listed(title="Out of Darkness, Light", event_date="2026-12-04", start_time="7:30 PM",
                     location="Church of Saint Joseph", source_name="Great River Chorale", source_uid="fb:1137578548737768")
    festival = item(title="Great River Chorale", start="2026-12-04T19:30:00-06:00", end=None, place="Church of St. Joseph",
                    source_name="JoeTown WinterWalk Festival", source_url="https://greatriverchorale.org")
    mass = listed(title="Mass", event_date="2026-11-22", start_time="10 AM", location="Church of St. Joseph",
                  source_name="Church of Saint Joseph", source_uid="cc:1")
    liturgy = item(title="Liturgy of the Word for Children", start="2026-11-22T10:00:00-06:00", end=None,
                   place="Church of St. Joseph", source_name="Church of Saint Joseph", source_uid="cc:2",
                   source_url="https://church-of-st-joseph-470993.churchcenter.com/calendar")
    workshop = listed(title="Thanksgiving Centerpiece Workshop", event_date="2026-11-25", start_time="6 PM",
                      location="The Bloom Room at Sunny Mary Meadow", source_name="Sunny Mary Meadow",
                      source_uid="page:2026-11-25T1800:centerpiece-thanksgiving-workshop")
    klass = item(title="Thanksgiving Centerpiece Class", start="2026-11-25T18:00:00-06:00", end=None,
                 place="The Bloom Room at Sunny Mary Meadow", source_name="Sunny Mary Meadow",
                 source_url="https://www.facebook.com/events/28537505465927282/")
    choir = listed(title="All College Choir", event_date="2026-12-06", start_time="3 PM", location="The Great Hall",
                   source_name="CSB SJU Campus Events", source_uid="4100040")
    season = item(title="Sing the Season: All College Choir", start="2026-12-06T15:00:00-06:00", end=None,
                  place="Abbey Church, Collegeville", source_name="CSB + SJU Music Department",
                  source_url="https://www.facebook.com/events/29330783379850695/")
    kick = listed(title="Varsity High Kick", event_date="2026-12-19", start_time="11:30 AM", location="Cathedral High School",
                  source_name="Cathedral High School", source_uid="bound:1")
    assert asked(festival, chorale) and asked(klass, workshop) and asked(season, choir)
    parents = listed(title="Apollo Parent Info Session", event_date="2027-01-07", start_time="4 PM", source_name="District 742",
                     location="Apollo's Resource Learning Center, Waite Park", source_uid="page:2027-01-07T1600:apollo-info-parent-session")
    assert asked(item(title="Apollo Parent Information Sessions", start="2027-01-07T16:00:00-06:00", end=None, place="Apollo High School",
                      source_name="Apollo High School", source_url="https://apollo.isd742.org/calendar"), parents), "Info is Information"
    assert not asked(liturgy, mass), "one source's own two ids are two events, as before"
    assert not asked(dict(klass, start="2026-11-25T10:00:00-06:00"), workshop), "another start"
    assert not asked(item(title="Junior Varsity High Kick", start="2026-12-19T11:30:00-06:00", end=None,
                          place="Cathedral High School", source_name="Cathedral High School",
                          source_url="https://gobound.com/x"), kick), "another level"
    assert not asked(dict(season, title="Hockey Night"), choir), "two hosts, no word in common"
    assert not asked(item(title="Apollo vs Tech", start="2026-12-06T15:00:00-06:00", end=None, place="The Great Hall",
                          source_name="Apollo High School", source_url="https://gobound.com/y"),
                     listed(title="Tech vs Apollo", event_date="2026-12-06", start_time="3 PM", location="The Great Hall",
                            source_name="Tech High School", source_uid="bound:2")), "a game has its own rules"


def t_post_about_a_listed_game_is_asked():
    """SJUJohnnies' Facebook post "SJU Football NCAA Playoff Game" sat beside the calendar's "SJU Football vs Hanover"
    on Nov 28 as a second card (watch-every-place 56): a post after a listed game is asked; a calendar game after a
    listed post is never folded into it."""
    def asked(new, old):
        return bool(run([new], [old])["ask_events"])
    game = listed(title="SJU Football vs Hanover", event_date="2026-11-28", start_time="12 PM", location="Clemens Stadium",
                  source_name="SJU Athletics", source_uid="sidearm:1", sport="Football", team_ids=["sju", "hanover"])
    post = item(title="SJU Football NCAA Playoff Game", start="2026-11-28T12:00:00-06:00", end=None, place="Clemens Stadium",
                source_name="SJUJohnnies", source_url="https://www.facebook.com/events/1/", interest="watch_sports")
    assert asked(post, game), "a post about a listed game is asked"
    listed_post = listed(title="SJU Football NCAA Playoff Game", event_date="2026-11-28", start_time="12 PM",
                         location="Clemens Stadium", source_name="SJUJohnnies", source_uid="fb:1")
    calendar = item(title="SJU Football vs Hanover", start="2026-11-28T12:00:00-06:00", end=None, place="Clemens Stadium",
                    source_name="SJU Athletics", source_url="https://gojohnnies.com/x", interest="watch_sports")
    assert is_game(calendar) and not asked(calendar, listed_post), "a calendar game is never folded into a post"
    # Both new in one read, the game first (the post first is never asked: two cards, as before): the model's yes
    # keeps the game, and the post is its Mention.
    calendar = dict(calendar, trust="secondhand")  # so only being a game keeps it
    r = run([calendar, post])
    said = plan([calendar, post], [], TODAY, INTERESTS, asked_events={event_key(r["ask_events"][0][0]): event_key(r["events"][0]["row"])}) \
        if r["ask_events"] else None
    assert said and len(said["events"]) == 1 and said["events"][0]["row"]["title"] == "SJU Football vs Hanover", \
        said and [e["row"]["title"] for e in said["events"]]
    # A listed game with no time, the post's time filled in: it keeps its sport and teams.
    timeless = dict(game, start_time=None, all_day=True)
    said = plan([post], [timeless], TODAY, INTERESTS, asked_events={event_key(run([post], [timeless])["ask_events"][0][0]): timeless["id"]})
    row = said["events"][0]["row"]
    assert row["title"] == "SJU Football vs Hanover" and row["sport"] == "Football" and row["team_ids"] == ["sju", "hanover"], row

def t_an_event_read_again_in_other_words():
    """The three doubles and the copy that came back on 2026-12-28 (watch-every-place 72)."""
    game = listed(id="g1", title="Apollo Boys Basketball vs Champlin Park", event_date="2026-12-30", start_time="5:30 PM",
                  location="St. Cloud Apollo High School", source_name="Apollo High School", source_uid="bound:77",
                  sport="Boys Basketball", team_ids=["apollo", "champlin-park"])
    post = item(title="Apollo vs Champlin Park", start="2026-12-30T17:30:00-06:00", end=None, place="Apollo HS, St. Cloud",
                source_name="Apollo High School", source_url="https://www.facebook.com/apollo/posts/1", interest="watch_sports")
    for p in (post, dict(post, interest=None), dict(post, start="2026-12-30", all_day=True)):
        r = run([p], [game])
        assert outcome(r, 0) == "merged" and [g["id"] for g in r["events"]] == ["g1"] and not payloads(r)["p_events"], (p, r["outcomes"])
    for other in (dict(post, start="2026-12-30T19:00:00-06:00"), dict(post, title="Apollo vs Tech"), dict(post, title="Apollo Hockey vs Champlin Park"),
                  dict(post, source_name="Tech High School")):
        assert outcome(run([other], [game]), 0) == "published", other
    # The copy taken out, its post now with another place: the listed game's Mention, and the copy stays out.
    copy = listed(id="g2", title="Apollo vs Champlin Park", event_date="2026-12-30", start_time="5:30 PM", location="Apollo",
                  source_name="Apollo High School", source_uid="page:2026-12-30T1730:apollo-champlin-park-vs", status="rejected",
                  review_reason="other", category="watch_sports")
    for rows in ([copy, game], [game, copy]):
        r = run([post], rows)
        assert [g["id"] for g in r["events"]] == ["g1"] and not payloads(r)["p_events"], r["outcomes"]
    assert run([post], [copy])["events"][0]["status"] == "pending", "with no twin showing, a change is another look"
    # The live copy keeps the words it was given, though the copy taken out reads otherwise.
    live = listed(id="b1", title="Jindo Music Bingo", event_date="2027-01-02", location="Bad Habit Brewing", source_name="Bad Habit Brewing",
                  source_uid="page:2027-01-02T1900:bingo-jindo-music")
    out = dict(live, id="b2", title="Music Bingo", source_uid="page:2027-01-02T1900:bingo-music", status="rejected", review_reason="other")
    r = run([item(title="Music Bingo", start="2027-01-02T19:00:00-06:00", end=None, place="Bad Habit Brewing", source_name="Bad Habit Brewing")], [out, live])
    assert [g["id"] for g in r["events"]] == ["b1"] and not payloads(r)["p_events"], r["events"]
    # One letter off: the model is asked. Two other workshops of one Saturday are not.
    press = dict(source_name="Bruno Press", source_url="https://mcbrunopress.com/workshops", place="Bruno Press", start="2027-01-16", end=None, all_day=True)
    was = listed(title="Stationery Saturday", event_date="2027-01-16", start_time=None, all_day=True, location="Bruno Press",
                 source_name="Bruno Press", source_uid="page:2027-01-16:saturday-stationery")
    assert run([item(title="Stationary Saturday", **press)], [was])["ask_events"], "one letter off"
    assert not run([item(title="Typewriter Saturday", **press)], [was])["ask_events"], "another workshop"
    assert one_slip("kilnwork", "kilnworks") and one_slip("concert", "concret") is False and not one_slip("yoga", "toga")


def t_two_new_copies_one_read():
    """Two hosts' copies new in one read: the second is asked about the first, and the model's yes keeps one, by the
    usual order (the place's own host's)."""
    peony = item(title="Black Friday", start="2026-11-27T05:00:00-06:00", end=None, place="White Peony Boutique",
                 source_name="White Peony Boutique", source_url="https://whitepeonyboutique.com/pages/events")
    wr = item(title="Black Friday Event with White Peony", start="2026-11-27T05:00:00-06:00", end=None, place="",
              source_name="WR Home & Clothing Co.", source_url="https://www.facebook.com/events/1652320912939132/",
              trust="secondhand")
    r = run([peony, wr])
    assert len(r["ask_events"]) == 1 and r["ask_events"][0][1][0]["title"] == "Black Friday", r["ask_events"]
    said = plan([peony, wr], [], TODAY, INTERESTS, asked_events={event_key(r["ask_events"][0][0]): event_key(peony_row)}) \
        if (peony_row := r["events"][0]["row"]) else None
    assert [outcome(said, 0), said["outcomes"][1]] == ["published", ("merged", "with #1 'Black Friday' (the model says)")] \
        and len(said["events"]) == 1, said["outcomes"]


def t_same_event_question_and_answer():
    """The message lays each new Event over the rows it may be, with their Abouts; an answer counts only with its row's
    title said back, so a number that slipped joins nothing."""
    row = {"title": "Sing the Season: All College Choir", "event_date": "2026-12-06", "start_time": "3 PM",
           "all_day": False, "location": "Abbey Church, Collegeville", "source_name": "CSB + SJU Music Department",
           "description": "Songs in many languages."}
    cands = [{"id": "c0694c82", "title": "All College Choir", "event_date": "2026-12-06", "start_time": "3 PM",
              "all_day": False, "location": "The Great Hall", "source_name": "CSB SJU Campus Events"},
             {"id": "x", "title": "Hockey Night", "event_date": "2026-12-06", "start_time": "3 PM", "all_day": False,
              "location": None, "source_name": "CSB SJU Campus Events"}]
    text = event_questions([(row, cands)], date(2026, 11, 22), {"c0694c82": "The non-auditioned choir's concert."})
    assert "## Event 1: Sing the Season: All College Choir, listed by CSB + SJU Music Department: Sun Dec 6, 3 PM, at " \
           "Abbey Church, Collegeville. Songs in many languages." in text \
        and "  1. All College Choir, listed by CSB SJU Campus Events: Sun Dec 6, 3 PM, at The Great Hall. The " \
            "non-auditioned choir's concert." in text and "  2. Hockey Night, listed by CSB SJU Campus Events: Sun Dec 6, " \
            "3 PM, at no place." in text, text
    got = same_event_answers('{"event": 1, "same_as": 1, "title": "All College Choir"}\n{"event": 2, "same_as": 1}\n'
                             '{"news": 1, "same_as": 1}', [(row, cands), (row, cands)])
    assert got == {1: 0, 2: None}, got
    assert same_event_answers('{"event": 1, "same_as": 2, "title": "All College Choir"}', [(row, cands)]) == {1: None}


def t_an_event_that_is_its_hosts_news_is_asked():
    """Sunny Mary Meadow's Facebook post was the News "flower subscriptions" (Dec 16, with its prices); its Instagram post
    a day later made the Event "Flower subscription sale", the same sale, and the feed judge took it out (BP app backlog
    79). Now the model is asked with that News beside it: keep "news" (or no keep) leaves the Event out, keep "event" puts
    it up and takes the News out (hide_news), null leaves both. A News of a change, one taken out, another story or a
    game is never asked."""
    news = {"id": "e8ab7df0", "title": "flower subscriptions", "blurb": "$200 a card, $550 for all three; sold in person first.",
            "source_name": "Sunny Mary Meadow", "place_entry_id": None, "status": "published",
            "created_at": "2026-10-12T20:40:00-05:00", "published_at": "2026-10-12T20:40:00-05:00"}
    sale = item(title="Flower subscription sale", start="2026-10-20T09:00:00-05:00", end=None, place="Market at the Meadow",
                source_name="Sunny Mary Meadow", source_url="https://www.instagram.com/p/Dg-ypu4I-yr/",
                source_uid="page:2026-10-20:flower-sale-subscription", blurb="")
    r = plan([sale], [], TODAY, INTERESTS, history=[news])
    assert outcome(r, 0) == "published" and [(row["title"], [c["id"] for c in cands]) for row, cands in r["ask_events"]] \
        == [("Flower subscription sale", ["e8ab7df0"])], r["ask_events"]
    batches, (_, events) = questions(r, [sale], TODAY)
    assert "  1. News written Oct 12: flower subscriptions. $200 a card, $550 for all three; sold in person first." \
        in batches[0] and events == [["Sunny Mary Meadow\npage:2026-10-20:flower-sale-subscription",
                                      [["news:e8ab7df0", "flower subscriptions"]]]], (batches, events)
    key, events = events[0][0], json.loads(json.dumps(events))
    line = lambda keep: '{"event": 1, "same_as": 1, "title": "flower subscriptions"' + (f', "keep": "{keep}"' if keep else "") + "}"
    assert event_answers(events, line(None)) == {key: {"news": "e8ab7df0", "keep": "news"}}, "no keep: the live News stays"
    out = plan([sale], [], TODAY, INTERESTS, history=[news], asked_events=event_answers(events, line("news")))
    assert outcome(out, 0) == "repeat" and not out["events"] and not out["hide_news"] and not out["ask_events"], out["outcomes"]
    up = plan([sale], [], TODAY, INTERESTS, history=[news], asked_events=event_answers(events, line("event")))
    assert outcome(up, 0) == "published" and [(n["id"], row["title"]) for n, row in up["hide_news"]] \
        == [("e8ab7df0", "Flower subscription sale")], (up["outcomes"], up["hide_news"])
    calls = []
    db = type("Db", (), {"rest": lambda self, *a, **k: calls.append(a)})()
    said = ["- Taken out, its Event says more: News 'flower subscriptions' (Sunny Mary Meadow), now the Event "
            "'Flower subscription sale' on 2026-10-20"]
    assert hide_news(up, db, dry_run=True) == said and not calls, "a dry run writes nothing"
    assert hide_news(up, db) == said and calls == [("PATCH", "board_items?id=eq.e8ab7df0&status=eq.published",
                                                    {"status": "archived"})], calls
    both = plan([sale], [], TODAY, INTERESTS, history=[news], asked_events=event_answers(events, '{"event": 1, "same_as": null}'))
    assert outcome(both, 0) == "published" and not both["hide_news"] and not both["ask_events"], both["outcomes"]
    row = r["ask_events"][0][0]
    for other in [dict(news, title="Flower subscriptions sold out"), dict(news, status="archived"),
                  dict(news, title="Tulip bulbs are in"), dict(news, id=None), dict(news, source_name="Milk & Honey Ciders")]:
        assert not news_told(row, [other], TODAY), other
    game = plan([dict(sale, title="Cathedral vs Apollo", game={"sport": "Basketball", "teams": ["Cathedral", "Apollo"]})], [], TODAY, INTERESTS,
                history=[dict(news, title="Cathedral beats Apollo")])
    assert not game["ask_events"], "a game is never asked about a News"


def t_repeat_questions_saved_and_answered():
    """The morning's questions as saved (repeats-asked.json, events-asked.json) and read back from the helpers' lines."""
    today = date(2026, 11, 22)
    soon = {"title": "Closing for the Season Soon", "source_name": "The North Table", "published_at": "2026-11-20T00:00:00-06:00"}
    news = [{"kind": "news", "title": f"Closing {i}", "source_name": "The North Table", "page": p}
            for i, p in enumerate(["instagram-1", "instagram-2", "instagram-2", None, "instagram-5"])]
    row = {"title": "Black Friday Event", "event_date": "2026-11-27", "start_time": "5 AM", "source_name": "WR Home",
           "source_uid": "fb:1"}
    copy = dict(row, title="Black Friday", source_name="White Peony", source_uid="page:x")
    result = {"ask": [(n, [soon]) for n in news], "ask_events": [(row, [dict(copy, id="238ea1de"), copy])]}
    batches, (asked, events) = questions(result, news + ["unreadable line"], today)
    assert len(batches) == 3 and batches[1].startswith("Today is") and "## News 5, posted by" in batches[1] \
        and "## Event 1: Black Friday Event" in batches[2], batches
    assert [keys for keys, _ in asked] == [["The North Table\nclosing 0", "The North Table\npage:instagram-1"],
                                           ["The North Table\nclosing 1"], ["The North Table\nclosing 2"],
                                           ["The North Table\nclosing 3"],
                                           ["The North Table\nclosing 4", "The North Table\npage:instagram-5"]], \
        "two News from one page keep only their titles' keys"
    assert events == [["WR Home\nfb:1", [["238ea1de", "Black Friday"], ["White Peony\npage:x", "Black Friday"]]]], events
    asked, events = json.loads(json.dumps(asked, default=str)), json.loads(json.dumps(events))
    lines = '{"news": 1, "same_as": 1, "title": "Closing for the Season Soon"}\n{"news": 2, "same_as": null}\n' \
            '{"event": 1, "same_as": 2, "title": "Black Friday"}\n'
    assert news_answers(asked, lines, lines) == ({"The North Table\nclosing 0": soon, "The North Table\npage:instagram-1": soon,
                                                  "The North Table\nclosing 1": None}, 2)
    assert news_answers(asked, lines, '{"news": 1, "same_as": null}') == (
        {"The North Table\nclosing 0": None, "The North Table\npage:instagram-1": None}, 1), "one helper alone holds nothing back"
    assert event_answers(events, lines) == {"WR Home\nfb:1": "White Peony\npage:x"}
    assert questions({"ask": [], "ask_events": []}, [], today) == ([], ([], []))



def t_news_cases_are_the_databases():
    """When a News shows and leaves, and which kinds show, as the database's News card says: the shared cases in
    supabase/tests/news_cases.json, which news_card.test.mjs runs through the Town feed, Following and Liked."""
    cases = json.loads((Path(__file__).resolve().parents[2] / "supabase/tests/news_cases.json").read_text())["cases"]
    for c in cases:
        assert (c["category"] in NEWS_CATEGORIES) == (c["shows_at"] is not None), c["name"]
        if c["shows_at"]:
            shows, leaves = local(c["shows_at"]), local(c["leaves_at"])
            assert news_times(c) == (shows, leaves), (c["name"], news_times(c))
            assert news_lasts_until(c) == max(shows + timedelta(NEWS_DAYS), leaves), c["name"]
    assert {c["category"] for c in cases if c["shows_at"]} == NEWS_CATEGORIES, "each kind the reads show has a case"


def t_college_page_game():
    """SJU's own Facebook page (the registry's "SJU Athletic Activities") posted "SJU Football vs DePauw: NCAA Third Round"
    (Dec 5): a game, read off the title as the Athletics calendar's are, so its next read keeps the game card (BP app
    data-audit 05, GM-04: the 7:30 PM social read on Nov 29 wrote it back to a plain Event). A page's name makes no
    team: an opponent no team goes by stays a plain card."""
    teams = {"saint-johns": "saint-johns", "saint-johns-university": "saint-johns", "depauw": "depauw"}
    post = lambda title: item(title=title, start="2026-12-05T12:00:00-06:00", end=None, place="Clemens Stadium",
                              town="Collegeville", area="campus", source_name="SJU Athletic Activities",
                              source_url="https://www.facebook.com/SJUJohnnies/posts/1", interest="watch_sports")
    r = plan([post("SJU Football vs DePauw: NCAA Third Round"), post("SJU Hockey vs Bethel")], [], TODAY, INTERESTS,
             teams=teams)
    rows = {e["row"]["title"]: e["row"] for e in r["events"]}
    game = rows["SJU Football vs DePauw: NCAA Third Round"]
    assert (game["sport"], game["team_ids"], game["occasion"]) == ("Football", ["saint-johns", "depauw"], "NCAA Third Round"), game
    assert rows["SJU Hockey vs Bethel"]["team_ids"] is None and "bethel" not in teams, "a page's name makes no team"


TESTS = [t_its_own_host_takes_it_over, t_the_host_is_who_puts_it_on, t_school_only_event_goes_to_its_followers, t_a_news_still_showing_is_asked_about, t_college_page_game, t_news_cases_are_the_databases, t_website_opens_a_page_for_people, t_price_kept_whole, t_another_hosts_facebook_event_is_asked, t_same_event_asked_only_when_it_may_be, t_post_about_a_listed_game_is_asked, t_an_event_read_again_in_other_words, t_two_new_copies_one_read,
         t_same_event_question_and_answer, t_an_event_that_is_its_hosts_news_is_asked, t_repeat_questions_saved_and_answered, t_news_repeats_an_event, t_a_title_names_its_own_day, t_facebook_event_read_again, t_made_with_other_businesses, t_a_weekly_repost_past_the_feed_is_a_repeat, t_a_repeat_is_asked_about, t_a_news_is_held_back_only_when_two_helpers_agree, t_gender_only_as_a_page_says, t_ages_only_as_a_source_says, t_read_with_no_time_keeps_the_listed_time, t_one_facebook_event_is_one, t_news_state_initials_tell_nothing, t_one_host_no_place_is_one, t_real_copies, t_one_host_two_names, t_two_hosts_one_place_inside_another, t_two_hosts_an_address_names_its_shops, t_two_hosts_copy_kept,
         t_two_hosts_maybe_the_same, t_title_names_other_host, t_two_hosts_no_place_asked, t_two_hosts_kept_apart, t_one_place_two_names, t_followers_only, t_place_entry, t_wording, t_interest_list_is_the_apps, t_event_or_news, t_official_one_mention, t_everything_kept_goes_live, t_news_repeat_left_out,
         t_one_news_one_link, t_newsroom_marked_from_the_registry, t_area_news, t_game_story_teams, t_news_same_link_this_week, t_news_says_when_it_ends, t_closings_wait, t_a_dated_news_blocks_its_repeat_until_its_day, t_one_post_is_one_news, t_news_look_back_is_the_feeds_week, t_news_shouted_or_hyphened_is_one,
         t_all_day_a_day_apart_is_one, t_no_time_joins_the_timed_one, t_later_read_fills_the_time, t_merge_true_pair,
         t_merge_near_miss_kept_apart, t_posted_twice, t_same_time_no_place, t_no_place_is_its_posters_own, t_place_is_not_its_title, t_reread_updates, t_the_clock_is_kept, t_a_wrong_time_stays_right, t_back_home_is_no_move, t_social_reread_keeps_own_page, t_post_link_known_after_its_week, t_places_by_the_names_their_hosts_use, t_admin_status_kept, t_a_game_has_a_team_from_here, t_misread_comes_back, t_cancelled, t_show_from_by_size, t_kept_out_when_nobody_can_go,
         t_interest_checked, t_area, t_past_and_invalid_skipped, t_writes_are_one_safe_call,
         t_description_cut_at_a_word, t_city_meeting_end_and_place, t_game, t_teams_from_their_names, t_all_day_run_keeps_its_last_day, t_show_joins_only_its_run, t_show_under_a_new_name_is_one, t_a_shows_nights_replace_its_run,
         t_long_titles_shortened_and_kept, t_news_titles_fit_their_two_lines, t_short_levels_kept_apart, t_one_host_listed_twice,
         t_one_meet_under_three_bound_ids, t_a_section_meet_listed_again, t_one_school_meet_from_league_and_own_calendar, t_moved_meet_from_another_school, t_a_move_needs_its_own_words, t_one_bound_game_one_event, t_college_page_game]


def selftest():
    failed = 0
    for t in TESTS:
        try:
            t()
        except Exception as e:  # a failing rule, or one not built yet
            failed += 1
            print(f"FAIL {t.__name__}: {type(e).__name__}: {e}")
    print(f"{len(TESTS) - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("items", nargs="?", help="the judged items, one JSON object per line")
    ap.add_argument("--existing", help="'db', or a JSON file of the events already in the list")
    ap.add_argument("--news", help="'db', or a JSON file of this week's News already in the app (with --apply, db by default)")
    ap.add_argument("--today", help="YYYY-MM-DD; default today in Chicago")
    ap.add_argument("--town", default=DEFAULT)
    ap.add_argument("--sql", help="write the live write as SQL to this file")
    ap.add_argument("--apply", action="store_true", help="write to the database (service role key in the environment)")
    ap.add_argument("--ask", metavar="MODEL", help="ask MODEL (sonnet) about News the word rules leave, through Claude Code "
                                                   "on this Mac (sources/models/repeat.md); the morning job's helpers ask it there")
    ap.add_argument("--before", help="with --news db: only rows made before this time (ISO, with offset), to replay a morning")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    if not args.items or not args.existing:
        ap.error("needs the judged items and --existing (the merge rule checks the list)")
    town = lookup(args.town)
    items = []
    for ln in Path(args.items).read_text().splitlines():
        try:
            items.append(json.loads(ln)) if ln.strip() else None
        except ValueError:
            items.append(f"unreadable line: {ln[:60]}")
    existing = listed_in_db() if args.existing == "db" else json.loads(Path(args.existing).read_text())
    interests = interest_ids()
    if not interests:
        sys.exit(f"no interests read from {INTERESTS_SWIFT}: has Interests.all changed shape?")
    today = date.fromisoformat(args.today) if args.today else datetime.now(LOCAL).date()
    # A live write always checks this week's News: the database no longer drops a link it already has.
    news_from = args.news or ("db" if args.apply else None)
    news = [] if not news_from else news_in_db() if news_from == "db" else json.loads(Path(news_from).read_text())
    # What the News's places already have, for the cheap model's question (smooth-mornings 16): with the News from db.
    history = history_in_db(items, today, before=args.before) if news_from == "db" else None
    if args.before:
        news = [r for r in news if local(r["created_at"]) < local(args.before)]
    teams = known_teams() if args.apply else None
    r = plan(items, existing, today, interests, town, teams=teams, recent_news=news, history=history)
    if r["ask"] and args.ask:
        asks = r["ask"]
        from check_flags import ask
        brief, text = REPEAT_MODEL.read_text(), repeat_questions(asks, today)
        got = same_story_both(ask(args.ask, brief, text)[0], ask(args.ask, brief, text)[0], asks)  # two helpers, as the morning
        r = plan(items, existing, today, interests, town, teams=teams, recent_news=news, history=history,
                 asked={repeat_key(n): got.get(i) for i, (n, _) in enumerate(asks, 1)})
    report(items, r)
    if args.sql:
        Path(args.sql).write_text(to_sql(r, today))
        print(f"[judged] SQL for the live write: {args.sql} (not run)")
    if args.apply:
        print(f"[judged] written: {json.dumps(apply(r))}")
        print("\n".join(mark_signups(r)) or "[judged] no sign-ups closed or opened")
        print("\n".join(take_over(r)) or "[judged] no Event changed hosts")


if __name__ == "__main__":
    main()
