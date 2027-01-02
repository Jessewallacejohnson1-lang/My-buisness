#!/usr/bin/env python3
"""
read_events.py: the registry's sources that need no model, read exactly and handed to
write_judged.py as judged items (ADR-013, ADR-021; BP app docs/plans/watch-every-place,
tickets 10 and 11).

Calendar feeds, and sites whose pages are built by JavaScript (a plain fetch of the page
reads almost nothing), are read from the data itself by a small reader per kind of site:
exact dates, no model. A source is read when its entry is active and it names a `reader:`
(an iCal feed needs none):

  ical                an iCal feed (the City's)
  pathify             a Pathify campus portal's public events JSON (CSB/SJU's my.csbsju.edu);
                      the calendars to read are in the source's own url
  cars511             Minnesota 511's road reports within `miles` of `around` (its map's feed)
  finalsite-calendar  a Finalsite calendar page, this month and next (?cal_date=). Its iCal
                      export sits under the robots-disallowed /fs/, read only where the school
                      said yes (`descriptions`, Kennedy): each event's own words; with
                      `own_calendar_only`, only the school's own calendar, not the district's beside it (Tech);
                      `calendars` names who puts on a calendar's events when it is another body's (the
                      district's on Kennedy's page)
  csbsju-music        the CSB/SJU music department's season page, a page made by hand: each concert on
                      campus, on its ensemble's row
  abbey               Saint John's Abbey's page for a season, made by hand: Christmas's Masses and Holy Week's services
  finalsite-news      a Finalsite news page: titles only, dated the day first seen; the story
                      pages are robots-disallowed (Kennedy); `boards` names who posts a board's stories
                      when it is another body's (the district's "742 News" on Kennedy's page)
  civicplus-hcms      CivicPlus's content service: news, notices and events, read with the
                      read-only token the county's own page gives every visitor, taken fresh
                      each run and never stored (Stearns County; Jesse, 2026-10-14)
  rec1                a Rec1 registration catalog's programs (the City's rec sign-ups), read from
                      the JSON its own page loads; each program once, at its next date
  mshsl               the Minnesota State High School League's schedule data for one school
                      (`league_id`, `team` as the league names it): varsity games, meets and
                      tournaments in the next four weeks at venues within 20 miles (NEARBY)
  gobound             a school's Bound activities calendar (its iCal export): every event of every
                      activity; plays, concerts and clubs within 20 miles and games at the levels in
                      `game_levels` (Kennedy's middle school) for everyone, the rest for followers only;
                      varsity games within 20 miles stay the league's
  hometeamsonline     a town baseball team's HomeTeamsOnline season page (`team` as the schedules name it): its
                      games in the next 90 days at parks within 20 miles, one Event for a game two of ours play
  igniter             a junior hockey team's Igniter ticket site (`team`, `venue`, `town`): its home games
  tix                 a junior hockey team's Tix.com ticket list, the JSON its page loads (`team`, `venue`, `town`):
                      its home games
  sidearm             a college's SIDEARM Sports calendar feed (gojohnnies.com, gobennies.com): every game and
                      meet; home games as the portal's, the rest for those who follow the college
  diocese             the diocesan paper's iCal feed (The Central Minnesota Catholic): Events within 20 miles,
                      in person, each once, hosted by who its description names

Every request goes through run.py's fetch, so robots rules and Crawl-delay are obeyed on
every run, not only on the day a reader was written (ADR-014). A source that fails is named
in the summary and the others carry on.

What the readers keep (Jesse, 2026-10-14): events in the next 90 days, and News. Each is one
sure mention at its source's trust, sized everyday (it shows two weeks ahead), with an
interest only where the calendar says what it is: games Watch sports, the library
Library & books, the Monastery Faith. CSB/SJU: the public calendars named in the registry,
home games only (no away games, rec-center classes or halftime shows), and a repeating
event once, at its next date, with its calendar's description but a game's (only its title and
links; Jesse, 2026-10-19). 511: road work as News. Stearns County: news and notices from
the last 7 days, and events only in the town (ADR-019). Every St. Joseph source's events
are kept wherever they happen (the spec's Area rule, amending ADR-021's in-town-only rule).
High school games (Jesse, 2026-10-14): played within 20 miles; the same
game from both teams is one Event, a tournament day one Event; playoff games are notable; a
playoff game with no opponent yet waits. On a morning every school was read, a game gone from
the schedules is marked cancelled by the writer (Jesse, 2026-10-15); a school whose schedule came
back with nothing on it is left out of that, so its games stay as they are (Jesse, 2026-10-27).
A game goes in only when a school or club read here plays in it (Jesse, 2026-12-29, BP app watch-every-place 77; it
replaces "whichever schools play"): ours() says whose teams play, the writer leaves the rest out and names them, and a
game's host and link are a school's that plays in it, never the school's that only lends its gym.
Games arrive complete (BP app smooth-mornings 06): every game the league, Bound and the CSB/SJU
Athletics calendars bring has a title that names both teams, however long (game_title, the title-and-place
rules), and an About made of its schedule's facts (game_about), so no game reaches the morning's
titles or describe work.

Dry-run by default (ADR-009): prints what each reader found. `--items FILE` writes the
judged items, one per line, for the writer, which merges them with what is already listed
and writes the SQL; it sets each event's show-from day too:

  python3 sources/scripts/read_events.py --items items.jsonl [--include-proposed] [--reader mshsl]
  python3 sources/scripts/write_judged.py items.jsonl --existing existing.json --sql out.sql
  python3 sources/scripts/read_events.py --selftest
"""

import argparse, html, json, math, re, sys, urllib.error
from collections import Counter
from time import sleep
from urllib.parse import quote, unquote, urlencode, urljoin, urlparse
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parent))
from db import Db, DbError, key_headers
from registry import find_root, load
from run import fetch, firecrawl, read_page, to_text, deadline, late, part_state, resume_part
from morning_run import Part
from towns import TOWNS
import writer_wins
from where import IN_PERSON_NOT, NEAR_TOWNS, town_of, venue_of

DAYS_AHEAD = 90
LOCAL = ZoneInfo("America/Chicago")
# A day a place is shut or a school day runs short. It waits until a week before (BP app town-feed 50). "Holiday" alone
# isn't one: a day off is News from the day it's read.
CLOSING = re.compile(r"\b(closed(?! caption)|closure|no school|no classes|late start|early (release|dismissal))\b", re.I)
CLOSING_DAYS = 7
# Something to know rather than go to is News, even with a date (ADR-021): a closing, holiday hours, a day off ("Holiday").
# A holiday with a start time is somewhere to go, and so is a sale, a party or a market with its own days (BP app
# town-feed 47: the monastery's "Holiday Sales"; watch-every-place 44: Spirit 92.9's "Holiday Hope Event", 6 to 8 PM).
NEWS = re.compile(CLOSING.pattern + r"|\bholiday (?:hours|schedule|break)\b", re.I)
DAY_OFF = re.compile(r"\bholiday\b(?!.*\b(?:sales?|events?|concerts?|part(?:y|ies)|meetings?|markets?|open house)\b)", re.I)
SAMPLES = Path(__file__).resolve().parent / "samples"


def day_line(day, last=None):
    """A closing's day on its card, which shows no date of its own: "Thursday, Nov 26", or "Nov 25 to Nov 28"."""
    return f"{day:%b} {day.day} to {last:%b} {last.day}" if last and last > day else f"{day:%A, %b} {day.day}"


def is_news(title, all_day):
    return bool(NEWS.search(title) or all_day and DAY_OFF.search(title))


def judged(entry, src, **kw):
    """One item in write_judged.py's contract. No model read it: it is sure, sized everyday,
    and as trusted as the registry says its source is. A calendar's closing says when it goes up, and its day when
    the calendar has no words for it (BP app town-feed 50); a road report is News as soon as it's known."""
    if kw.get("kind") == "news" and kw.get("start") and kw.get("category") != "road" and CLOSING.search(kw["title"]):
        day = date.fromisoformat(kw["start"][:10])
        kw["shows_from"] = (day - timedelta(CLOSING_DAYS)).isoformat()
        last = date.fromisoformat(kw["end"][:10]) if kw.get("end") else None
        kw["blurb"] = kw.get("blurb") or day_line(day, last)
    shift = kw.get("blurb") and not kw.get("all_day") and "T" in (kw.get("start") or "") and about_shift(kw["start"], kw["blurb"])
    for k in ("start", "end") if shift else ():
        if "T" in (kw.get(k) or ""):
            t = datetime.fromisoformat(kw[k])
            kw[k] = ((t.astimezone(LOCAL) if t.tzinfo else t) + shift).isoformat()
    return {"kind": "event", "all_day": False, "place": "", "town": None, "area": "announced",
            "source_name": entry["_name"], "trust": src.get("trust") or "official", "sure": True,
            "size": "everyday", "interest": None, **kw}


def about_shift(start, about):
    """A calendar's clock exactly 12 hours off the one its own About gives: the About's wins, so 12 hours one way or
    the other. "Unplugged at Alcuin" was entered at 7 to 8 AM and its About ends "7-8pm" (BP app smooth-mornings 17).
    None when the About gives no such clock, or also gives the calendar's own ("Serving 7-10am, tickets till 7pm")."""
    at, said = datetime.fromisoformat(start), set()
    at = at.astimezone(LOCAL) if at.tzinfo else at
    for m in CLOCK.finditer(about):
        hour = int(m[1]) % 12 + (12 if m[5].lower() == "p" else 0)
        if m[3] and int(m[1]) % 12 > int(m[3]) % 12:
            hour = (hour + 12) % 24  # "11-1pm" starts at 11 AM
        said.add((hour, int(m[2] or 0)))
    if (at.hour, at.minute) in said or ((at.hour + 12) % 24, at.minute) not in said:
        return None
    return timedelta(hours=12 if at.hour < 12 else -12)


def plain(markup):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", markup or ""))).strip()


# Where one sentence ends and the next begins: not after "St.", "Nov.", "a.m." or an initial, only before a capital.
SENTENCE_END = re.compile(r"(?<=[.!?])(?<!\b[A-Z]\.)(?<!\b(?:St|Mr|Dr|Ms|Mt)\.)(?<![ap]\.m\.)\s+(?=[A-Z\"“])")


def news_line(text, limit=writer_wins.FIELDS["news line"]["max"]):
    """A News second line from a reader the judge never sees, held to judge.md's limit (writer_wins.FIELDS) (BP app
    inside-cards 12): the whole sentences that fit, else none. Never cut mid-sentence."""
    line = ""
    for sentence in SENTENCE_END.split(text or ""):
        longer = f"{line} {sentence}".strip()
        if len(longer) > limit:
            break
        line = longer
    return line or None


def said(text):
    """The text, or None when it says nothing but a link: the City's feed gives each event's
    page as its description, and an Event page's About is never a bare link (Jesse, 2026-10-19)."""
    return text if text and re.sub(r"https?://\S+", "", text).strip() else None


def utc_local(stamp):
    return datetime.fromisoformat(stamp.replace("Z", "+00:00")).astimezone(LOCAL)


def ahead(day, today):
    return today <= day <= today + timedelta(days=DAYS_AHEAD)


# A game's title and About (BP app smooth-mornings 06) ------------------------------------

TITLE_MAX = writer_wins.FIELDS["title"]["max"]  # past it the Town's Event of the day poster takes three lines
# A school's kind after its name, which the level already says: "Willmar MS", "North Junior High".
SCHOOL_KIND = re.compile(r"\s+(?:MS|Middle School|Junior High|Jr\.? High|High School|School)$")
LEVEL_SHORT = {"Middle school": "MS"}  # "C-squad" stays whole: the merge rule tells it from varsity by it


# A school whose league name is longer than what neighbours, and its team's short_name in the app, call it. In a title
# only: short_team's name is also a team's id and what live scores match on.
TITLE_NAMES = {"Heritage Christian Maple Grove": "Heritage Christian",
               "Heritage Christian Academy Maple Grove": "Heritage Christian"}

# A hyphen inside one school's own name, not between a co-op's towns: "Totino-Grace" is no "Totino", "UW-Stout" no "UW".
ONE_NAME = re.compile(r"^(?:Totino|UW|MSU|Minnesota|Concordia|University\b.*)-")


def game_title(teams, sport, level=""):
    """A game's title by the title-and-place rules, "<home> <sport> vs <away>", then " · <level>"
    below varsity. Both teams are always named, with the boys or girls and the level (Jesse, 2026-12-24, BP app
    event-of-the-day 03). Past 40 characters it gives up only this, a little at a time and never cutting a word: a
    school's kind ("Willmar MS" is "Willmar"); a co-op's or district's later towns ("Sartell-Sauk Rapids" is
    "Sartell"); the level's long form ("8th", "MS"). Then it stays as long as it is."""
    names, lv = [TITLE_NAMES.get(t, t) for t in teams], level

    def title():
        return f"{names[0]} {sport} vs {names[1]}" + (f" · {lv}" if lv else "")
    if len(title()) > TITLE_MAX:
        names = [SCHOOL_KIND.sub("", n) for n in names]
    if len(title()) > TITLE_MAX:
        names = [n if ONE_NAME.match(n) else short_team(n.split("-")[0]) for n in names]
    if len(title()) > TITLE_MAX:
        lv = LEVEL_SHORT.get(lv) or re.sub(r"^(\d+th) grade\b", r"\1", lv, flags=re.I)
    return title()


def plays_for(team, school):
    """A team is this registry school's, its co-op's included: "St. Cloud Apollo" and Apollo High
    School, "Sartell-Sauk Rapids" and Sartell High School."""
    name, team = re.sub(r" (Area )?(High|Community) School$", "", school).lower(), short_team(team).lower()
    return name == team or name in team.split("-")


_OURS = None


def team_words(name):
    """A team's name to compare: "St. Cloud / ROCORI" is "st cloud-rocori", "Kimball Area" "kimball"."""
    return re.sub(r"[^a-z0-9 -]", "", short_team(name).lower())


def ours(teams):
    """The registry's entries whose team is one of these two, the first team's first; [] for a game between two teams
    from away (BP app watch-every-place 77). A school's team goes by its entry's name, its `team` or an `aka`, and a
    co-op by any of its towns ("Royalton-Upsala") or a name on a member's `coops` ("River Lakes")."""
    global _OURS
    if _OURS is None:
        _OURS = {}
        for e in load(Path(__file__).resolve().parents[2])[0]:
            read = [s for s in e.get("sources") or [] if s.get("reader") in TEAM_READERS]
            if e.get("status") != "active" or not read:
                continue
            college = [n for s in read for n in SIDEARM_TEAMS.get(SIDEARM_HOSTS.get(
                urlparse(s["url"]).netloc.removeprefix("www.")), ())[1:]]
            for n in {e["_name"], re.sub(r" (High )?School$", "", e["_name"]),
                      re.sub(r" (Area )?(High|Community) School$", "", e["_name"]), *(e.get("aka") or ()),
                      *college, *(s["team"] for s in read if s.get("team")), *(n for s in read for n in s.get("coops") or ())}:
                _OURS.setdefault(team_words(n), []).append(e)
    out = []
    for t in teams:
        names = [team_words(t), team_words(SCHOOL_KIND.sub("", t))]
        # "North" alone is no school of ours: "North Junior High" is, and North St. Paul is written "North".
        found = next((_OURS[n] for n in names if n in _OURS), None) or [e for n in names[1].split("-") for e in _OURS.get(n, ())]
        out += [e for e in found if e not in out]
    return out


def game_about(level, sport, home, away, hosted=True, occasion=None, many=False):
    """A game's About from its schedule alone: its level and sport, who hosts whom (or who plays
    whom, on ground that is neither's), and the night or playoff round the schedule names. Never
    where: the page's place line says that (inside-cards 14, Jesse 2026-11-08). Nothing here to
    research, so the describe layout leaves games out. `many`: the home side is a nickname, which names the players,
    "Norsemen host" (a school's name, "Little Falls hosts", is one; watch-every-place 50)."""
    what = f"{level} {sport.lower()}".strip()
    who = f"{home} {'host' if many else 'hosts'} {away}" if hosted else f"{home} and {away} play"
    return f"{what[:1].upper()}{what[1:]}: {who}." + (f" {occasion}." if occasion else "")


# iCal ------------------------------------------------------------------------------------

def unfold(text):
    return re.sub(r"\r?\n[ \t]", "", text)


def unescape(v):
    v = v.replace("\\n", "\n").replace("\\N", "\n").replace("\\,", ",").replace("\\;", ";").replace("\\\\", "\\")
    v = html.unescape(re.sub(r"<[^>]+>", " ", v))
    return re.sub(r"[ \t]+", " ", v).strip(" -\n")


def parse_ics(text):
    """Each VEVENT as {NAME: (params, value)}."""
    out = []
    for block in unfold(text).split("BEGIN:VEVENT")[1:]:
        ev = {}
        for line in block.split("END:VEVENT")[0].splitlines():
            m = re.match(r"([A-Z\-]+)((?:;[^:]*)?):(.*)", line.strip("\r"))
            if m:
                ev[m.group(1)] = (m.group(2), m.group(3))
        out.append(ev)
    return out


def when(prop):
    """(local datetime or date, all_day) from a DTSTART/DTEND property."""
    params, v = prop
    v = v.strip()
    if "VALUE=DATE" in params or re.fullmatch(r"\d{8}", v):
        return date(int(v[:4]), int(v[4:6]), int(v[6:8])), True
    dt = datetime.strptime(v.rstrip("Z"), "%Y%m%dT%H%M%S")
    if v.endswith("Z"):
        return dt.replace(tzinfo=timezone.utc).astimezone(LOCAL), False
    tz = re.search(r"TZID=([^;:]+)", params)
    # A WordPress events plugin on a site left at UTC labels the town's own clock "UTC": Sal's feed
    # said 18:30 UTC for its 6:30 PM bingo (2026-10-20). A real UTC time ends in Z.
    # ponytail: every TZID=UTC feed reads as town time (the city's, the Monastery's and Rod & Gun's
    # say America/Chicago); one that truly means UTC would read 5 to 6 hours late, so give it a
    # registry flag if one shows up.
    zone = tz and tz.group(1) not in ("UTC", "GMT", "Etc/UTC") and ZoneInfo(tz.group(1))
    return dt.replace(tzinfo=zone or LOCAL).astimezone(LOCAL), False


def clock(dt):
    """'6 PM' / '6:30 PM', the way clubs write start_time."""
    h = dt.strftime("%I").lstrip("0")
    return f"{h} {dt.strftime('%p')}" if dt.minute == 0 else f"{h}:{dt.strftime('%M %p')}"


def page_url(ev, feed_url):
    """A link a person can open. CivicPlus feeds (the City's) give each event a relative URL
    pointing back at the feed itself; the event's own page is Calendar.aspx?EID=<UID>."""
    url = urljoin(feed_url, unescape(ev["URL"][1])) if "URL" in ev else feed_url
    if "iCalendar.aspx" in url:
        host = urlparse(feed_url)
        return f"{host.scheme}://{host.netloc}/Calendar.aspx?EID={ev['UID'][1].strip()}"
    return url


def ical_items(text, entry, src, today):
    out = []
    for ev in parse_ics(text):
        if "DTSTART" not in ev or "UID" not in ev:
            continue
        start, all_day = when(ev["DTSTART"])
        if not ahead(start if all_day else start.date(), today):
            continue
        title = unescape(ev.get("SUMMARY", ("", ""))[1])
        end = when(ev["DTEND"])[0] if "DTEND" in ev else None
        if all_day:  # an all-day DTEND is the day after the last; a run over days keeps its last day
            last = end - timedelta(days=1) if end and not isinstance(end, datetime) else None
            end = last if last and last > start else None
        out.append(judged(entry, src, kind="news" if is_news(title, all_day) else "event", title=title,
                          start=start.isoformat(), end=end and end.isoformat(), all_day=all_day,
                          # "St. Joseph MN 56374" alone is no place; the writer drops it.
                          place=unescape(ev.get("LOCATION", ("", ""))[1]),
                          blurb=said(unescape(ev.get("DESCRIPTION", ("", ""))[1])),
                          source_url=page_url(ev, src["url"]), source_uid=ev["UID"][1].strip()))
    return out


def read_ical(src, entry, today):
    # read_page, as the watch reads it: a server that refuses our client gets Firecrawl. Sal's 403s
    # BlockPartyBot (robots.txt too) and answers a browser, so its feed went unread from 2026-11-14.
    return ical_items(read_page(src["url"], "ical")[1], entry, src, today)


# CSB/SJU: Pathify ------------------------------------------------------------------------

# Each campus calendar names who is hosting, because the card shows it as the host.
CAMPUS_HOSTS = {"Campus Events": "CSB SJU Campus Events", "CSB Athletics": "CSB Athletics",
                "SJU Athletics": "SJU Athletics", "Library": "CSB SJU Libraries",
                "St. Benedict's Monastery": "Saint Benedict's Monastery",
                "School of Theology": "Saint John's School of Theology"}
# A calendar whose events are at home gives only the street address; the card names the place.
CAMPUS_HOMES = {"St. Benedict's Monastery": ("104 Chapel Lane", "Saint Benedict's Monastery")}
# A campus listing that gives only a street address, and the place at it (title-and-place, The place line).
CAMPUS_ADDRESSES = {"14215 Fruit Farm Road": "Episcopal House of Prayer, Collegeville",
                    # Saint John's listing names only its rink; Saint Ben's writes the town first.
                    "Herb Brooks National Hockey Center": "St. Cloud, Minn., Herb Brooks National Hockey Center"}
CAMPUS_INTERESTS = {"CSB Athletics": "watch_sports", "SJU Athletics": "watch_sports",
                    "Library": "books", "St. Benedict's Monastery": "faith"}
# Campus Events also lists what only students go to: career workshops and fairs (Jesse, 2026-10-14).
STUDENT_ONLY = re.compile(r"admission event|networking workshop|charting conversations|employer tabling|"
                          r"johnnie development institute|\bJDI\b|exploration fair|study session", re.I)
# Hockey's home rinks are in St. Cloud (BP app game-card 09; Jesse, 2026-11-05, yes to counting those two as home).
HOME_GAME = re.compile(r"\b(st\.?|saint) joseph\b|collegeville|herb brooks national hockey center|ritsche arena", re.I)
# ponytail: SJU's own building names, for a place with no town in it. A building not listed
# reads as St. Joseph; add it here when one shows up wrong.
SJU = re.compile(r"collegeville|\bsju\b|saint john'?s|st\.? john'?s|alcuin|learning commons|\bquad\b|sexton|"
                 r"clemens stadium|haws field|palaestra|guild hall|luke hall|pengl|simons|abbey", re.I)


def campus_town(place):
    m = re.search(r"([A-Z][A-Za-z.' ]+?),\s*(?:MN|Minn\.)", place)
    town = m.group(1).strip() if m else "Collegeville" if SJU.search(place) else "St. Joseph"
    return "St. Joseph" if re.fullmatch(r"(st\.?|saint) joseph", town, re.I) else town


# A playoff round in an opponent's place: "vs MIAC Quarterfinals", "vs TBD: MIAC Quarterfinals".
ROUND = re.compile(r"^(tbd|tba)$|\b(quarterfinals?|semifinals?|finals?|playoffs?)\b", re.I)


def campus_game(title, place, host, hosted=True):
    """An Athletics calendar's game as the writer reads it ("SJU Football vs Concordia: Homecoming",
    tidy_title and game_of, so the card reads the same), and its About from the schedule's facts
    (smooth-mornings 06): (title, About), or (title, None) for a meet. `hosted`: played at the college's own place."""
    from write_judged import tidy_title, tidy_place, game_of  # the writer imports this file
    read = tidy_title(title, host, event=False)  # a game keeps its night's name, however long
    g = game_of({"source_name": host}, read)
    if not g:
        return title, None
    (home, away), night, place = g["teams"], g["occasion"], tidy_place(place)
    if ROUND.search(away):  # its opponent still to come
        away, night = f"the {night if ROUND.match(away) and night else away}", None
    return read, game_about("", g["sport"], home, away, hosted=hosted, occasion=night)


def campus_blurb(markup, cal):
    """The calendar's own description as plain text, a line to each paragraph, for the Event
    page's About (Jesse, 2026-10-19). None for an Athletics calendar: its description is only the
    title and the links to its stream and tickets (a game's About is its facts, campus_game)."""
    if "Athletics" in cal:
        return None
    paras = (plain(p) for p in re.split(r"</p>|<br\s*/?>", markup or "", flags=re.I))
    return "\n".join(p for p in paras if p) or None


def pathify_url(url, today):
    after, before = (datetime.combine(d, time(), LOCAL).astimezone(timezone.utc)
                     for d in (today, today + timedelta(days=DAYS_AHEAD)))
    fields = "".join(f"&field={f}" for f in ("id", "title", "start_date", "end_date", "all_day", "start_day",
                                             "calendar__name", "recurrence_rule", "location", "description",
                                             "ticket_url"))
    return (f"{url}{'&' if '?' in url else '?'}in_range_after={after:%Y-%m-%dT%H:%M:%SZ}"
            f"&in_range_before={before:%Y-%m-%dT%H:%M:%SZ}{fields}&paginate=false&published=true")


TITLE_CLOCK = re.compile(r"(\d{1,2})(?::(\d\d))?\s*([ap])\.?\s?m\b\.?", re.I)


def title_clock(title, start, end):
    """A title that opens with its own time beats the calendar's: "9 p.m. Student Mass" was
    entered at 9 AM (2026-10-20), and Campus Ministry holds it at 9 PM."""
    m = TITLE_CLOCK.match(title)
    if not m:
        return start, end
    shift = start.replace(hour=int(m[1]) % 12 + (12 if m[3].lower() == "p" else 0), minute=int(m[2] or 0)) - start
    return start + shift, end and end + shift


SHOW_SITTING = timedelta(hours=4)  # open this long a day, on two or more days a week: a show (an exhibit), not a performance


def show_runs(rows):
    """The repeating listings that are one show open for days (Reflection: Selected Works, Mon to Sat 10 to 9,
    Oct 28 to Dec 14): by title, the last day it is open. The calendar lists each day under its own id, so
    without this each day was a new Event and the morning picked it again (BP app town-feed 62). A play on
    three nights sits under four hours and stays a card a night."""
    last = {}
    for r in rows:
        rule, start, end = r.get("recurrence_rule") or "", r.get("start_date"), r.get("end_date")
        days = re.search(r"BYDAY=([A-Z,]+)", rule)
        if r.get("all_day") or not (days and "," in days[1] and start and end):
            continue
        if utc_local(end) - utc_local(start) >= SHOW_SITTING:
            day = utc_local(start).date().isoformat()
            last[r["title"].strip()] = max(last.get(r["title"].strip(), day), day)
    return last


CUT_OFF = re.compile(r"(\u2026|\.\.\.)\s*$")
BOLD_LINE = re.compile(r"<p>\s*<strong>([^<]+)</strong>\s*</p>", re.I)


def campus_title(title, markup):
    """A title the calendar cut off with an ellipsis is a teaser, and the name is its About's first line in bold, a whole
    paragraph: the School of Theology's talk of 2027-01-29 came as "What does it mean to “love our enemies”…?…", which the
    app shortened to "Loving Our Enemies", so the diocese's copy, under the real "And Who is My Enemy?", stood as a second
    card (BP app town data loop, ledger 943 and 944). With no such line the title stays."""
    if not CUT_OFF.search(title):
        return title
    m = BOLD_LINE.search(markup or "")
    return " ".join(html.unescape(m.group(1)).split()) if m else title


def pathify_items(rows, entry, src, today):
    site = urlparse(src["url"])
    out, series, shows = [], set(), show_runs(rows)
    for r in sorted(rows, key=lambda r: r["start_date"]):
        cal = (r.get("calendar") or {}).get("name") or ""
        title, place = campus_title(r["title"].strip(), r.get("description")), re.sub(r",\s*USA$", "", (r.get("location") or "").strip())
        address, home_name = CAMPUS_HOMES.get(cal, (None, None))
        if address and place.startswith(address):
            place = home_name
        place = next((name for a, name in CAMPUS_ADDRESSES.items() if place.startswith(a)), place)
        if "Athletics" in cal and ("group exercise" in place.lower() or "dance team" in title.lower()
                                   or not HOME_GAME.search(place)):
            continue  # a rec-center class, a halftime show or an away game
        if STUDENT_ONLY.search(title):
            continue  # a visit day, a career workshop: for students, not neighbours
        if r.get("recurrence_rule"):
            if (cal, title) in series:
                continue  # a repeating event shows once, at its next date
            series.add((cal, title))
        if r.get("all_day"):
            start, last = r.get("start_day") or r["start_date"][:10], (r.get("end_date") or "")[:10]
            end = last if last > start else None  # Festival of Cultures runs Nov 9 to 14
        else:
            at, until = title_clock(title, utc_local(r["start_date"]), r.get("end_date") and utc_local(r["end_date"]))
            start, end = at.isoformat(), until and until.isoformat()
            if title in shows and r.get("recurrence_rule") and shows[title] > start[:10]:
                end = shows[title]  # open to its last day: one Event the whole run
        if not ahead(date.fromisoformat(start[:10]), today):
            continue
        news = is_news(title, bool(r.get("all_day")))
        about = campus_blurb(r.get("description"), cal)
        if "Athletics" in cal:
            title, about = campus_game(title, place, CAMPUS_HOSTS.get(cal, f"CSB SJU {cal}"))
        out.append(judged(entry, src, kind="news" if news else "event", category="campus" if news else None,
                          title=title, start=start, end=end, all_day=bool(r.get("all_day")),
                          place=place, town=campus_town(place), area="campus",
                          blurb=about,
                          source_name=CAMPUS_HOSTS.get(cal, f"CSB SJU {cal}"), interest=CAMPUS_INTERESTS.get(cal),
                          # Its sign-up page when the calendar names one, so the Event page's link
                          # registers in one tap and the describe step reads its fee and dates (BP app
                          # event-details; Jesse, 2026-10-29); the id stays the calendar's.
                          source_url=(r.get("ticket_url") or "").strip()
                          or f"{site.scheme}://{site.netloc}/public/events/{r['id']}",
                          # A show keeps one id for its whole run, so each morning's read is the same Event.
                          source_uid=f"run:{title}" if title in shows and r.get("recurrence_rule") else str(r["id"])))
    return out


def read_pathify(src, entry, today):
    return pathify_items(json.loads(fetch(pathify_url(src["url"], today))[1]), entry, src, today)


# CSB/SJU music: the department's season page, made by hand, no feed (BP app nothing-scheduled 01) ---------------

MUSIC_DAY = re.compile(r"(Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day,\s+([A-Z][a-z]+)\s+(\d{1,2})\b")
# A clock time in words: "3 PM", "3:30 p.m.", "3pm", a range's first time taking the second's half of the day ("3-5 PM",
# "3 to 5 p.m."). Groups: hour, minute, the range's end hour and minute, a or p. The music page, the meeting times and
# event_parts read it.
CLOCK = re.compile(r"\b(\d{1,2})(?::(\d\d))?\s*(?:(?:-|–|—|to)\s*(\d{1,2})(?::(\d\d))?\s*)?([ap])\.?\s?m\b\.?", re.I)
# The campus a place line ends with; the Benedicta Arts Center is CSB's. A place with none is off campus and left out.
MUSIC_CAMPUS = {"SJU": ("saint-johns", "Collegeville"), "CSB": ("saint-benedict", "St. Joseph"),
                "BAC": ("saint-benedict", "St. Joseph")}
# The joint ensembles, as both colleges' activity rows name them (BP app school-activities 01).
MUSIC_ACTIVITIES = [(n, re.compile(r"\b" + n.replace("'", "['’]").replace("-", " ").replace(" ", r"[-\s]+") + r"\b", re.I))
                    for n in ("All-College Choir", "Chamber Choir", "Women's Choir", "Men's Chorus", "Brass Choir",
                              "Orchestra", "Wind Ensemble", "Jazz Ensemble", "Guitar Ensemble", "Vocal Performance Workshop")]


def music_day(m, today):
    """The page gives no year: the year, of last, this or next, whose date falls on the weekday it names."""
    month = datetime.strptime(m.group(2)[:3], "%b").month
    for year in (today.year - 1, today.year, today.year + 1):
        try:
            d = date(year, month, int(m.group(3)))
        except ValueError:
            continue
        if d.strftime("%A") == m.group(1) + "day":
            return d
    return None


def music_at(day, clock, end=False):
    h, mi = (clock.group(3), clock.group(4)) if end else (clock.group(1), clock.group(2))
    hour = int(h) % 12 + (12 if clock.group(5).lower() == "p" else 0)
    return datetime.combine(day, time(hour, int(mi or 0)), LOCAL).isoformat()


def music_items(page, url, entry, src, today):
    """Each performance on campus: a block's title, then lines of days (a time on the line or the next), each run
    of days closed by its place ("Gertken Organ Studio, SJU"). A bold line before the days names them instead (a
    tour's "Chamber Choir Home Concert"). It lands on its ensemble's row at the college whose campus it is at. The
    past events at the page's foot are never read."""
    out = []
    for block in re.split(r'<div class="wp-block-cover[" ]', page.split('id="past-events"')[0])[1:]:
        head = re.search(r"<p [^>]*has-large-font-size[^>]*>(.*?)</p>", block, re.S)
        when = head and re.search(r'<p class="has-text-align-center[^>]*>(.*?)</p>', block[head.end():], re.S)
        if not when:
            continue
        about = re.search(r"<details.*?</summary>\s*<p[^>]*>(.*?)</p>(.*?)</details>", block, re.S)
        # "All-College Choir" as the campus calendar writes it, so the two copies are one Event: the writer reads a
        # hyphen inside a word as no break ("Boo-tique").
        title, name, days = re.sub(r"(?<=[a-z])-(?=[A-Z])", " ", plain(head.group(1))), None, []
        for line in filter(None, (plain(x).strip(" •") for x in re.split(r"<br\s*/?>", when.group(1)))):
            day = MUSIC_DAY.match(line)
            if day:
                last = MUSIC_DAY.search(line, day.end())
                days.append([music_day(day, today), CLOCK.search(line), last and music_day(last, today)])
            elif CLOCK.fullmatch(line):
                for d in days:
                    d[1] = d[1] or CLOCK.fullmatch(line)
            elif days:
                place = re.fullmatch(r"(.+?),\s*(SJU|CSB|BAC)", line)
                for first, clock, last in days if place else ():
                    if not first or not ahead(first, today):
                        continue
                    team, town = MUSIC_CAMPUS[place.group(2)]
                    what = name or title
                    act = next((n for n, pattern in MUSIC_ACTIVITIES if pattern.search(what)), None)
                    out.append(judged(entry, src, title=what, start=music_at(first, clock) if clock else first.isoformat(),
                                      end=(music_at(first, clock, end=True) if clock and clock.group(3)
                                           else last.isoformat() if last else None),
                                      all_day=not clock, place=place.group(1), town=town, area="campus",
                                      interest="live_music", blurb=plain(about.group(1)) if about else None, source_url=url,
                                      **({"price": "Free"} if about and re.search(r"\bfree\b", plain(about.group(2)), re.I)
                                         else {}),
                                      **({"activity_team": team, "activity_name": act} if act else {})))
                days = []
            else:
                name = line
    return out


def read_csbsju_music(src, entry, today):
    return music_items(fetch(src["url"])[1], src["url"], entry, src, today)



# Saint John's Abbey's season liturgies (BP app watch-every-place 90) -------------------------------------------------

# The Abbey's schedule page gives the weekday prayers; a season's own services have a page of their own. Christmas's is in
# the site's menu while it is up. Holy Week's was at /triduum in 2026, in no menu, and answers 404 the rest of the year.
ABBEY_SEASON = re.compile(r'href="(/[\w-]*(?:christmas|triduum|holy-week|easter)[\w-]*)"')
ABBEY_HOLY_WEEK = "/triduum"
ABBEY_MASS = re.compile(r"\b(?:mass|eucharist)\b(?!.*\bmidday prayer\b)", re.I)  # with Midday Prayer: the weekday Mass


def abbey_items(page, url, entry, src, today):
    """A season page's services. Holy Week's has a line for the day and time ("Holy Thursday, April 2, 8:00 p.m."), its year
    the one with that weekday, then the service's name, then its words. Christmas's names the day ("Christmas Eve") over
    a line for each prayer, of which the Masses are kept ("10:00 pm – Solemn Christmas Eucharist")."""
    rows = []
    for block in re.findall(r'class="sqs-html-content"[^>]*>(.*?)</div>', page, re.S):
        christmas = row = None
        for line in filter(None, map(plain, re.split(r"</(?:h\d|p)>|<br\s*/?>", block))):
            dated, clock, feast = MUSIC_DAY.search(line), CLOCK.search(line), re.fullmatch(r"Christmas (Eve|Day)", line)
            if feast:
                christmas = date(today.year, 12, 24 if feast[1] == "Eve" else 25)
            elif dated and clock:
                row = [music_day(dated, today), clock, None, []]
                rows.append(row)
            elif christmas and clock and clock.start() == 0 and ABBEY_MASS.search(line):
                rows.append([christmas, clock, line[clock.end():].strip(" –-"), []])
            elif row and not row[2]:
                row[2] = line
            elif row:  # a time has its own line on the Event page, never in the About
                row[3] += [s for s in SENTENCE_END.split(line) if not CLOCK.search(s)]
    return [judged(entry, src, title=title, start=music_at(day, clock), place="Abbey Church", town="Collegeville",
                   blurb=" ".join(words) or None, source_url=url)
            for day, clock, title, words in rows if day and title and ahead(day, today)]


def read_abbey(src, entry, today):
    page, out = fetch(src["url"])[1], []
    for path in dict.fromkeys([*ABBEY_SEASON.findall(page), ABBEY_HOLY_WEEK]):
        url = urljoin(src["url"], path)
        try:
            out += abbey_items(fetch(url)[1], url, entry, src, today)
        except urllib.error.HTTPError as ex:
            if path != ABBEY_HOLY_WEEK or ex.code != 404:  # Holy Week's page not up yet
                raise
    return out


# CSB/SJU Athletics: SIDEARM's calendar feeds (BP app sourcing-costs 04) ---------------------------------------------

# gojohnnies.com and gobennies.com run on SIDEARM Sports, whose calendar.ashx/calendar.ics lists the whole season: each
# game's place, start, stream and ticket links, and after it its result ("[W] ...", "W 3-1"). A home game comes as the
# portal's does (its host, title and About), so the writer keeps one card and the live scores follow it; a game or meet
# away is for those who follow the college (Jesse, 2026-11-30). A playoff game whose opponent or place is still to come
# waits, and the dance team's shows stay out, as on the portal.
SIDEARM_HOSTS = {"gojohnnies.com": "SJU Athletics", "gobennies.com": "CSB Athletics"}
SIDEARM_TEAMS = {"SJU Athletics": ("saint-johns", "Saint John's", "SJU"),
                 "CSB Athletics": ("saint-benedict", "Saint Benedict", "CSB")}
SIDEARM_GAME = re.compile(r"^(?:CSB|SJU) (?P<sport>.+?) (?P<how>vs\.?|at) (?P<them>.+)$")
SIDEARM_WAITS = re.compile(r"^(tbd|tba|high seed host)$", re.I)  # a place still to come
# Not a team: a playoff round ("NCAA Sweet Sixteen", "(MIAC Semifinals)"), a trip, a name still to come. A meet sport's
# opponent is its meet ("MIAC Championship") and stays.
SIDEARM_NO_TEAM = re.compile(r"^$|^(tbd|tba)$|\bncaa\b|\bmiac\b|\btrip\b", re.I)
SIDEARM_TICKETS = re.compile(r"Tickets:\s*(\S+)")
# The colleges' own ticket portal (vivenu) lists each home game with its lowest price, "$7.00" in its "from" box; a
# game sold elsewhere or free has none. A game's ticket price is that (BP app watch-every-place 51); robots.txt allows
# the section pages (it bars /api/, /ticket/ and checkout).
PORTAL = "tickets.csbsju.edu"
PORTAL_SECTION = re.compile(r"https://tickets\.csbsju\.edu/section/[\w-]+")
PORTAL_LISTING = re.compile(r'<a title="([^"]+)" class="other-event-box-link" href="(/event/[^"]+)">.*?<div class="from">(.*?)</div>'
                            r'.*?<span class="month[^"]*">(\w{3})</span><span class="date">(\d{1,2})</span>', re.S)


def money(x):
    """A price as a ticket site gives it, as people say it: 7.0 -> "$7", 11.5 -> "$11.50"."""
    return f"${x:,.2f}".removesuffix(".00")


def match_words(s):
    """A title's words for matching one site's game to another's: "SJU Basketball vs. Saint Mary&#x27;s" -> "sju basketball saint marys"."""
    return " ".join(w for w in re.sub(r"[^a-z0-9 ]", "", html.unescape(s).lower().replace("-", " ")).split() if w != "vs")


def portal_listings(page, today):
    """The portal section's games: {day, words, url, price}, price "From $7" when the listing gives one, else None."""
    out = []
    for chunk in page.split('<a title="')[1:]:
        m = PORTAL_LISTING.match('<a title="' + chunk)
        if not m:
            continue
        day = season_day(datetime.strptime(m[4], "%b").month, int(m[5]), today)
        cost = re.search(r"\$(\d[\d,]*(?:\.\d\d)?)", m[3])
        out.append({"day": day, "words": match_words(m[1]), "url": f"https://{PORTAL}{m[2]}",
                    "price": cost and "From " + money(float(cost[1].replace(",", "")))})
    return out


def portal_game(listings, url, day, sport, them):
    """The portal's listing for a game: its own page when SIDEARM links to it, else the one listing that day whose
    title names the sport and the other team; None when none or several do."""
    if not listings:
        return None
    own = [l for l in listings if l["url"] == url]
    if own:
        return own[0]
    found = [l for l in listings if l["day"] == day and match_words(sport) in l["words"] and match_words(them) in l["words"]]
    return found[0] if len(found) == 1 else None


def sidearm_items(text, entry, src, today, portal=None):
    from write_judged import COLLEGES, NOT_A_TEAM, tidy_title
    host = SIDEARM_HOSTS[urlparse(src["url"]).netloc.removeprefix("www.")]
    team, ours, short = SIDEARM_TEAMS[host]
    out = []
    for ev in parse_ics(text):
        get = lambda k: unescape(ev.get(k, ("", ""))[1])
        if "DTSTART" not in ev or "UID" not in ev:
            continue
        start, all_day = when(ev["DTSTART"])
        if not ahead(start if all_day else start.date(), today):
            continue
        title, place = re.sub(r"^\[[WLTN]\]\s*", "", get("SUMMARY")), get("LOCATION").strip(" ,")
        for college, name in COLLEGES:
            title = college.sub(name, title)
        title = re.sub(r"^(CSB|SJU) #\d+\s+", r"\1 ", title)  # "CSB #15 Hockey": the poll's ranking, not the sport
        g = SIDEARM_GAME.match(title)
        if not g or g["sport"].startswith("Dance") or SIDEARM_WAITS.match(place):
            continue
        # "DePauw (NCAA Third Round)", "Bethel - Alumnae Day": the team, then its night.
        m = re.fullmatch(r"(.*?)(?:\s*\((.+)\)|\s+-\s+(.+))?", g["them"].strip())
        them, night = re.sub(r"^#\d+\s+", "", m[1]).strip(), m[2] or m[3]
        meet = BOUND_MEET.search(g["sport"]) or NOT_A_TEAM.search(them)
        # A playoff game whose opponent is still to come, though a team sport's "NCAA Division III National
        # Championship" names a meet (town data loop 480).
        if not BOUND_MEET.search(g["sport"]) and SIDEARM_NO_TEAM.search(them):
            continue
        home = g["how"].startswith("vs") and bool(HOME_GAME.search(place))
        # A town campus_town reads from "<town>, Minn."; a place with none ("Naples, Fla.") is far.
        near = bool(HOME_GAME.search(place)) or bool(re.search(r",\s*(?:MN|Minn\.)", place)) \
            and campus_town(place) in NEAR_TOWNS
        kw = {}
        if home or meet:
            title, about = campus_game(title, place, host, hosted=home)
        else:
            # Away, or on ground neither college's: the host's team first (Jesse, title-and-place rules).
            teams = [them, ours] if g["how"] == "at" else [ours, them]
            title = game_title([them, short] if g["how"] == "at" else [short, them], g["sport"])
            about = game_about("", g["sport"], teams[0], teams[1], hosted=g["how"] == "at", occasion=night)
            kw["game"] = {"sport": g["sport"], "teams": teams, "occasion": night}
        url = (SIDEARM_TICKETS.search(get("DESCRIPTION")) or [None, None])[1] or get("URL").replace("&amp;", "&")
        # A home game the portal sells: its lowest price, and its own ticket page in place of the section's list.
        listing = home and urlparse(url).netloc == PORTAL and \
            portal_game(portal, url, start if all_day else start.date(), g["sport"], them)
        if listing:
            url = listing["url"]
            if listing["price"]:
                kw["price"] = listing["price"]
        end = when(ev["DTEND"])[0] if "DTEND" in ev and not all_day else None
        # A meet over days gives its last day's start as DTEND (data-audit 2027-01 APP-06): the last day alone, which the
        # writer ends at midnight. A night game that ends past midnight (before 6 AM) keeps its end.
        if end and end.date() > start.date() and end.hour >= 6:
            end = end.date()
        out.append(judged(entry, src, title=tidy_title(title, host, event=about is None), start=start.isoformat(),
                          end=end and end.isoformat(), all_day=all_day, place=place, town=campus_town(place) if near else None,
                          area="campus" if near else "announced", blurb=about, source_name=host,
                          interest="watch_sports", followers_only=not near, activity_team=team,
                          source_url=url, source_uid=f"sidearm:{ev['UID'][1].strip()}", **kw))
    if not out:
        return out  # a feed that came back empty, not a season called off
    return out + [{"kind": "schedule", "uid_prefix": "sidearm:", "from": today.isoformat(),
                   "through": (today + timedelta(DAYS_AHEAD)).isoformat(), "sources": [host]}]


SIDEARM_SCORE = re.compile(r"^([WLT]) (\d+)-(\d+)\b(?: \((?:[^;()\n]*; )?((?!OT\b)[A-Za-z][^,;()\n]*), (\d+)-(\d+)(?![-\d])[^)\n]*\))?", re.M)


def sidearm_results(text, today, days=3):
    """Each game of the last `days` days its feed gives a result for: its uid, as sidearm_items gives it, -> (the
    college's score, the other team's, its shootout). SIDEARM writes the college's own first ("L 117-176"); a meet's
    place ("Third (11 teams)") is no score (BP app sourcing-costs 05). A tie's shootout is who won it and the count,
    the winner's first: ("SJU", 1, 0) of "T 1-1 (OT; SJU, 1-0)", else None (BP app game-card 50)."""
    out = {}
    for ev in parse_ics(text):
        if "DTSTART" not in ev or "UID" not in ev:
            continue
        start, all_day = when(ev["DTSTART"])
        if not today - timedelta(days) <= (start if all_day else start.date()) <= today:
            continue
        m = SIDEARM_SCORE.search(unescape(ev.get("DESCRIPTION", ("", ""))[1]))
        if m:
            won = sorted((int(m[5]), int(m[6])), reverse=True) if m[1] == "T" and m[4] else None
            out[f"sidearm:{ev['UID'][1].strip()}"] = (int(m[2]), int(m[3]), won and won[0] > won[1] and (m[4], *won) or None)
    return out

def read_sidearm(src, entry, today):
    text = fetch(src["url"])[1]
    portal = []
    for section in sorted(set(PORTAL_SECTION.findall(text))):
        try:
            portal += portal_listings(fetch(section, headers={"Accept": "text/html"})[1], today)
        except Exception:  # no prices this morning; the games come in as before
            pass
    return sidearm_items(text, entry, src, today, portal)

# Minnesota 511 ---------------------------------------------------------------------------

# 511mn.org moved to a new map on 2026-10-21 and its old GraphQL address now answers with the
# map's page. The new map loads every road report in the state from one address; the ones on a
# road inside the box are kept. Closures and work zones are what the old map called road reports;
# the registry's address leaves out incidents (crashes came through from 2026-10-17 to 2026-11-01).


def box(lat, lon, miles):
    dlat, dlon = miles / 69.0, miles / (69.0 * math.cos(math.radians(lat)))
    return {"north": lat + dlat, "south": lat - dlat, "east": lon + dlon, "west": lon - dlon}


def points(coords):
    if isinstance(coords[0], (int, float)):
        yield coords
    else:
        for c in coords:
            yield from points(c)


def inside(geometry, b):
    """A report's point, or any point along its stretch of road, in the box."""
    return any(b["south"] <= lat <= b["north"] and b["west"] <= lon <= b["east"]
               for lon, lat in points(geometry["coordinates"]))


def road_items(features, entry, src, b):
    out = []
    for f in features:
        e = f["properties"]
        if e.get("active") is False or not inside(f["geometry"], b):
            continue
        about = re.sub(r"\s+", " ", to_text(e.get("description") or "").split("Comment:")[0]).strip()
        near = re.search(r"\((?:near )?([^)]+)\)", about)
        out.append(judged(entry, src, kind="news", category="road", all_day=True,
                          title=e["title"].strip().rstrip(".") + (f" near {near.group(1)}" if near else ""),
                          start=datetime.fromtimestamp(e["startTime"]["time"] / 1000, LOCAL).date().isoformat(),
                          blurb=about or None, source_url=f"https://511mn.org/events/{e['id']}",
                          source_uid=e["id"]))
    return out


def read_roads(src, entry, today):
    lat, lon = src["around"]
    return road_items(json.loads(fetch(src["url"])[1])["features"], entry, src, box(lat, lon, src.get("miles", 10)))


# Kennedy: Finalsite ----------------------------------------------------------------------

OCCURRENCE = re.compile(r'<a [^>]*data-occur-id="([^"]+)"[^>]*>')
# Where a title says it is: "PTO Meeting at Kennedy" is at the school (BP app school-search 09), "PTO Meeting at The
# House in Saint Joseph" at the place it names, which is its place line (inside-cards 44): the morning's place steps
# find its spot. ponytail: the school's first word or "the school" names it.
HELD_AT = re.compile(r"\s(?:at|@)\s+(.+)", re.I)
# A school's own gatherings reach those following it (Jesse, 2026-11-05: "following"): a banquet, a club's
# meeting, an assembly, the PTO. Its concerts, shows and school board stay everyone's.
SCHOOL_ONLY = re.compile(r"\b(banquet|club|assembly|assemblies|pto|pta|parent meeting|parent planning meeting|signing day)\b", re.I)
# The school's activities a calendar title names, so the event lands on each one's row (public.activity_has_event; BP app
# school-search 02): "Band/Choir/Orchestra Concert" is all three's, "PTO Meeting at Kennedy" the PTO's.
ACTIVITY_WORDS = {w.lower(): w for w in ("Band", "Choir", "Orchestra", "Knowledge Bowl", "Spelling Bee", "Geography Bee",
                                         "Robotics", "Musical", "One Act", "PTO", "Art Club")}
NAMES_ACTIVITY = re.compile(r"\b(" + "|".join(ACTIVITY_WORDS) + r")\b", re.I)


def calendar_activity(title, entry):
    """The activity fields a school calendar's event carries: the activities its title names, joined by "/", and
    followers only for the school's own gatherings."""
    named = "/".join(dict.fromkeys(ACTIVITY_WORDS[w.lower()] for w in NAMES_ACTIVITY.findall(title)))
    mark = {"activity_name": named} if named else {}
    if SCHOOL_ONLY.search(title):
        mark["followers_only"] = True
    return {"activity_team": bound_team(entry), **mark} if mark else {}


POINTS_AWAY = re.compile(r"(view|watch|click|see|visit|register|sign up)\b", re.I)


def finalsite_words(text):
    """{(title, local start "YYYY-MM-DDTHH:MM" or day): its words} from a Finalsite iCal export, and a repeating
    event's words under its title alone, for every date it repeats on."""
    words = {}
    for ev in parse_ics(text):
        if "SUMMARY" not in ev or "DTSTART" not in ev:
            continue
        about = said(unescape(ev.get("DESCRIPTION", ("", ""))[1]))
        # The export runs the school's lines together ("8am-10am7th/8th grade"), and keeps a link's words but not its
        # link ("View the schedule, watch meetings live"): a time's end starts a new line, and words that only point
        # at a link are none. ponytail: only am/pm ends a line; another join reads run together.
        about = about and not POINTS_AWAY.match(about) and re.sub(r"(?<=\d[ap]m)(?=\d)", "\n", about)
        if about:
            title, (start, all_day) = unescape(ev["SUMMARY"][1]), when(ev["DTSTART"])
            words[title if "RRULE" in ev else (title, start.isoformat()[:10 if all_day else 16])] = about
    return words


def finalsite_calendar_items(page, url, entry, src, today, words=None):
    """Each occurrence once (a long event repeats in every day box it spans), with the exact
    times from <time datetime>; an all-day one takes its days from the occurrence id, whose end is the
    morning after the last ("Winter Break", Dec 21 to Jan 2, is out through Jan 1). An event
    on the place's own calendar (`own_calendar`) with no place given is at the place. With `own_calendar_only`
    nothing else is read: a district calendar another school's page already gives (Tech; nothing-scheduled 01)."""
    out, seen = [], set()
    tags = list(OCCURRENCE.finditer(page))
    # An event's calendar: the label before it, or for an all-day run, whose box has none, its colour's.
    colours = dict(re.findall(r"""background:(#\w+)['"][^>]*title=['"]([^'"]*)['"]""", page))
    for i, m in enumerate(tags):
        occur = m.group(1)
        if occur in seen:
            continue
        seen.add(occur)
        marks = re.findall(r"""fsStyleSROnly['"]>([^<]*)<|border-color: (#\w+)""", page[tags[i - 1].end() if i else 0:m.start()])
        calendar = (marks[-1][0] or colours.get(marks[-1][1])) if marks else None
        if src.get("own_calendar_only") and calendar != src.get("own_calendar"):
            continue
        body = page[m.end():tags[i + 1].start() if i + 1 < len(tags) else len(page)]
        times = dict((k, v) for v, k in re.findall(r'<time datetime="([^"]+)" class="fs(Start|End)Time"', body))
        _, first, after = occur.split("_")
        start = times.get("Start") or first[:10]
        if not ahead(date.fromisoformat(start[:10]), today):
            continue
        last = (date.fromisoformat(after[:10]) - timedelta(1)).isoformat()
        title = html.unescape(re.search(r'title="([^"]*)"', m.group(0)).group(1)).strip()
        place = re.search(r'<div class="fsLocation">(.*?)</div>', body, re.S)
        place = plain(place.group(1)) if place else ""
        # By `calendar`, either quote: the district writes double quotes since November 2026, and a single-quote match
        # left 13 of Kennedy's rows with no place (BP app school-search 09).
        away = HELD_AT.search(title)
        away = away and not re.fullmatch(r"(?:the )?school", away[1].strip(), re.I) \
            and entry["_name"].split()[0].lower() not in away[1].lower() and away[1].strip()
        if not place and away:
            place = away
        elif not place and calendar == src.get("own_calendar"):
            place = entry["_name"]
        news = is_news(title, "Start" not in times)
        # Whose calendar it is on: the school's own, or another body's the page shows beside it (`calendars`). One that
        # names the school stays the school's. write_judged.who_hosts decides the host by it (BP app right-host).
        other = (src.get("calendars") or {}).get(calendar)
        whose = {"own_calendar": True} if calendar and calendar == src.get("own_calendar") else \
            {"marked_host": other} if other and entry["_name"].split()[0].lower() not in title.lower() else {}
        about = (words or {}).get((title, start[:16])) or (words or {}).get(title)
        out.append(judged(entry, src, kind="news" if news else "event", category="school" if news else None,
                          **({"blurb": about} if about else {}), title=title, start=start, end=times.get("End") or (last if last > start else None), all_day="Start" not in times,
                          place="" if place.lower() in ("multiple", "tbd", "tba") else place,
                          source_url=url, source_uid=occur, **({} if news else {**calendar_activity(title, entry), **whose})))
    return out


def read_finalsite_calendar(src, entry, today, get=None):
    get = get or fetch
    first = today.replace(day=1)
    # The school's yes to its feed is in the registry beside `descriptions` (Jesse, 2026-11-16).
    words = finalsite_words(get(src["descriptions"], owner_allows=True)[1]) if src.get("descriptions") else None
    out = []
    for month in (first, (first + timedelta(days=32)).replace(day=1)):
        url = f"{src['url']}?cal_date={month}"
        out += finalsite_calendar_items(get(url)[1], url, entry, src, today, words)
    return out


def finalsite_news_items(page, url, entry, src):
    """The posts carry no dates, so each one is News from the day it is first seen."""
    out = []
    for post_id, body in re.findall(r'<article [^>]*data-post-id="(\d+)"[^>]*>(.*?)</article>', page, re.S):
        head = re.search(r'class="fsTitle[^"]*"[^>]*>(.*?)</div>', body, re.S)
        if not head:
            continue
        link = re.search(r'href="([^"]+)"', head.group(1))
        summary = re.search(r'class="fsSummary"[^>]*>(.*?)</div>', body, re.S)
        story = html.unescape(link.group(1)) if link else url
        out.append(judged(entry, src, kind="news", category="school", title=plain(head.group(1)),
                          blurb=plain(summary.group(1)) if summary else None, source_url=story, source_uid=post_id))
        # A board another body runs (the district's on a school's page) names its own stories (BP app news 04).
        for board, owner in (src.get("boards") or {}).items():
            if f"/~board/{board}/" in story:
                out[-1]["source_name"] = owner
    return out


def read_finalsite_news(src, entry, today):
    return finalsite_news_items(fetch(src["url"])[1], src["url"], entry, src)


# Stearns County: CivicPlus HCMS ----------------------------------------------------------

# A crime story names a person; it waits in staging for Jesse instead of publishing.
CRIME = re.compile(r"\b(indicted|charged|arrested|sentenced|convicted|murder|homicide|assault|manslaughter)\b", re.I)
# Saint John's Outdoor University lists its programs on the county's calendar at SJU's street address,
# which the registry gives the Abbey; its own page (csbsju.edu) is closed to robots, so the county is
# how they arrive. Placed at Outdoor U, a copy lands on the listing already there (2026-11-03: eight
# wreath, print-making, Banff and owl nights doubled under the Abbey's picture).
OUTDOOR_U = re.compile(r"\bOutdoor U(?:niversity)?\b", re.I)


def hcms_token(page):
    m = re.search(r'hcmsClientToken\s*=\s*"([^"]+)"', page)
    if not m:
        raise RuntimeError("the county's page no longer carries hcmsClientToken")
    return m.group(1) if m.group(1).startswith("Bearer ") else f"Bearer {m.group(1)}"


def hcms_url(base, kind, top, orderby, where):
    return f"{base.rstrip('/')}/{kind}?" + urlencode(
        {"$top": top, "$skip": 0, "$orderby": orderby, "$filter": where}, quote_via=quote)


def field(data, name):
    value = data.get(name) or {}
    return value.get("iv", value.get("en")) if isinstance(value, dict) else None


# A notice that a quorum of commissioners may attend another group's meeting: nothing a neighbour goes to or acts on
# (Stearns County, taken out by hand Dec 1, 10 and 25; BP app town-data-loop, ledger 5).
QUORUM = re.compile(r"\bquorum\b", re.I)


def hcms_items(news, events, entry, src, today, town):
    out, page = [], src["token_page"]
    for x in news.get("items") or []:
        d = x["data"]
        if utc_local(field(d, "Date")).date() < today - timedelta(days=7):
            continue  # News older than 7 days leaves the Town feed anyway
        title = plain(field(d, "title"))
        if QUORUM.search(title):
            continue
        out.append(judged(entry, src, kind="news", title=title, sure=not CRIME.search(title),
                          blurb=news_line(plain(field(d, "description"))), source_url=page, source_uid=x["id"]))
    for x in events.get("items") or []:
        d = x["data"]
        at, loc = field(d, "eventdate") or {}, field(d, "location") or {}
        if (loc.get("zip") or "")[:5] not in town["zips"]:
            continue  # the county's events count only in the town (ADR-019)
        start, all_day = utc_local(at["startDate"]), bool(at.get("allDay"))
        if not ahead(start.date(), today):
            continue
        title = plain(field(d, "title"))
        if QUORUM.search(title):
            continue
        place = ", ".join(p for p in (loc.get("address1"), loc.get("city")) if p)
        if (loc.get("address1") or "").startswith("2850 Abbey Plaza") and OUTDOOR_U.search(plain(field(d, "description"))):
            place = "Outdoor U, SJU"
        out.append(judged(entry, src, kind="news" if is_news(title, all_day) else "event", title=title, all_day=all_day,
                          start=start.date().isoformat() if all_day else start.isoformat(),
                          end=None if all_day or not at.get("endDate") else utc_local(at["endDate"]).isoformat(),
                          place=place, area="town",
                          source_url=page, source_uid=f"{x['id']}:{at['startDate']}"))
    return out


def read_hcms(src, entry, today):
    auth = {"Authorization": hcms_token(fetch(src["token_page"])[1]), "Accept": "application/json"}
    since = datetime.combine(today, time(), LOCAL).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    news = fetch(hcms_url(src["url"], "news", 20, "data/Date/iv desc",
                          f"categories/any(c:c/id eq {src['news_category']})"), headers=auth)[1]
    events = fetch(hcms_url(src["url"], "event", 100, "data/eventdate/iv/startDate asc",
                            f"categories/any(c:c/id eq {src['event_category']}) and data/eventdate/iv/endDate ge {since}"),
                   headers=auth)[1]
    return hcms_items(json.loads(news), json.loads(events), entry, src, today, TOWNS[entry["_town"]])


# High school games: the Minnesota State High School League -------------------------------

# Games are read four weeks ahead: the longest lead time a game gets (a notable one).
GAME_DAYS = 28
LEAGUE = "https://www.mshsl.org"
# Venues within 20 miles of St. Joseph as the league writes them: (town, the school whose
# building it is, by its registry name). Measured 2026-10-14 and 2026-10-15 from Google Maps
# listings. A venue not listed counts as outside and is named in the dry run: measure it and
# add it here. Left out on purpose: Eden Valley-Watkins Football Field (20.3 mi), Stone
# Creek Golf Course (Foley, 21.5), Upsala High School (20.5).
NEARBY = {
    # Added 2026-12-05 (BP app data-audit 05, GM-01): St. John's Prep's gym, ROCORI's middle school gym, SJU's two arenas
    # (the holiday tournament) and Albany's gymnastics gym, all under 20 miles; their varsity games fell between the
    # league reader and Bound, which leaves a nearby varsity game to the league.
    "Albany Area Gymnastics Association": ("Albany", "Albany High School"),
    "Guild Hall": ("Collegeville", "St. John's Prep"),
    "ROCORI Middle School": ("Cold Spring", "ROCORI High School"),
    "ROCORI High School, ROCORI Middle School": ("Cold Spring", "ROCORI High School"),
    "St. John's University, Sexton Arena": ("Collegeville", None),
    "St. John's University Donald McNeely Spectrum": ("Collegeville", None),
    "Albany High School": ("Albany", "Albany High School"),
    "College of Saint Benedict": ("St. Joseph", None),
    "College of St. Benedict": ("St. Joseph", None),
    "Eden Valley-Watkins High School": ("Eden Valley", "Eden Valley-Watkins High School"),
    "Holdingford High School": ("Holdingford", "Holdingford High School"),
    "Kimball Area High School": ("Kimball", "Kimball Area High School"),
    "Kimball Golf Club": ("Kimball", None),
    "Municipal Athletic Complex": ("St. Cloud", None),
    "Powder Ridge": ("Kimball", None),
    "Radio Tower Field": ("Collegeville", None),
    # The River Lakes co-op's rink: ROCORI's league page lists its games from River Lakes' side (BP app data-audit 05, GM-02).
    "River Lakes Arena": ("Richmond", "ROCORI High School"),
    "River Lakes Civic Arena": ("Richmond", "ROCORI High School"),
    "River Oaks Golf Course": ("Cold Spring", None),
    "Riverview Intermediate School": ("Sartell", "Sartell High School"),
    "ROCORI High School": ("Cold Spring", "ROCORI High School"),
    "Royalton High School": ("Royalton", "Royalton High School"),
    "Saint John's University": ("Collegeville", None),
    "Sartell High School": ("Sartell", "Sartell High School"),
    "Sauk Rapids Arena East": ("Sauk Rapids", "Sauk Rapids-Rice High School"),
    "Sauk Rapids-Rice High School": ("Sauk Rapids", "Sauk Rapids-Rice High School"),
    "Sauk Rapids-Rice Middle School": ("Sauk Rapids", "Sauk Rapids-Rice High School"),
    "Scheels Athletic Complex": ("Sartell", "Sartell High School"),
    "St Cloud State University": ("St. Cloud", None),
    "St John's University - Gagliardi Field and Skalicky Seasonal Dome": ("Collegeville", None),
    "St. Cloud Apollo High School": ("St. Cloud", "Apollo High School"),
    "St. Cloud Cathedral High School": ("St. Cloud", "Cathedral High School"),
    "St. Cloud Municipal Athletic Complex": ("St. Cloud", None),
    "St. Cloud Tech High School": ("St. Cloud", "Tech High School"),
    "St. John's Prep": ("Collegeville", "St. John's Prep"),
    "Sta-Fit Gym": ("St. Cloud", None),
    "Sta-Fit Sartell": ("Sartell", None),
    "The King's Academy": ("Waite Park", None),
    "Warner Lake": ("Clearwater", None),
    "Whitney Recreation Center": ("St. Cloud", None),
    "Whitney Sports Complex": ("St. Cloud", None),
}
# A venue the league renamed, read as the name its listed games hold: a new name alone reads as a move, and one NEARBY
# lacks as a game called off (2026-12-29: 8 home games at the MAC).
RENAMED = {"Municipal Athletic Complex (MAC)": "Municipal Athletic Complex"}
NOT_GAMES = re.compile(r"^(music|robotics|speech|visual arts|one act play|debate|cheerleading|clay target)", re.I)
ONE_GENDER = {"Volleyball", "Gymnastics", "Softball"}
SPORT_WORDS = {"Cross Country Running": "Cross Country", "Swimming and Diving": "Swim",
               "Nordic Ski Racing": "Nordic Skiing", "Track and Field": "Track"}
# A row naming an event rather than an opponent: a meet, a tournament, an invitational. "CLC" is the Central Lakes
# Conference: "CLC Dance Team" is its dance meet, no team (BP app game-card 19).
NAMED = re.compile(r"\b(meet|tournament|tourney|invite|invitational|championships?|classic|jamboree|scrimmage|"
                   r"relays|section|conference|clc|true team|tri|triangular|quad|quadrangular|individuals|race|festival|"
                   r"showcase|show|competition|state)\b", re.I)
# A wrestling dual or duals day is a meet here too ("Dual", "Kiffmeyer Duels"; town-feed 94). Not in NAMED: team_seasons
# keeps a scored "Dual" in a team's record.
DUALS = re.compile(r"\bdu[ae]ls?\b", re.I)
PLAYOFF = re.compile(r"\b(section|state|true team|championships?|playoffs?)\b", re.I)
# The league lists varsity games; a row naming only a lower level, or a practice, is left out.
LOWER = re.compile(r"\b(jv|junior varsity|c-?squad|b-?squad|9th|freshman|practice|tryouts?)\b", re.I)
VARSITY = re.compile(r"\b(v|varsity)\b", re.I)
# A playoff row before its teams are known.
PLACEHOLDERS = {"", "vs", "tbd", "tba"}
# An opponent not decided yet: "St. Cloud Apollo OR Little Falls" (a playoff bracket).
UNDECIDED = re.compile(r"\bor\b", re.I)


def league_sports(page, today):
    """The school's own sports in season over the next four weeks, from its schedule page's
    settings: {activity id: (sport family, title words)}, e.g. 142: ("Soccer", "Girls Soccer")."""
    m = re.search(r'data-drupal-selector="drupal-settings-json">(.*?)</script>', page, re.S)
    if not m:
        raise RuntimeError("the league's page no longer carries its settings")
    s = json.loads(m.group(1))
    out = {}
    for a in s["activitiesList"]:
        season = s["activityDates"].get(str(a["id"]))
        if NOT_GAMES.match(a["name"]) or not season or not (
                season["start"] <= str(today + timedelta(GAME_DAYS)) and season["end"] >= str(today)):
            continue
        family, _, rest = a["name"].partition(", ")
        family = SPORT_WORDS.get(family, family)
        gender = rest if rest in ("Boys", "Girls") and family not in ONE_GENDER else ""
        out[a["id"]] = (family, f"{gender} {family}".strip(), season["start"], season["end"])
    return out


def short_team(name):
    """The team as neighbours say it: "Apollo", not "St. Cloud Apollo"; "Kimball", not
    "Kimball Area"; a co-op joined with a hyphen, since a title carries no slash."""
    name = re.sub(r"^St\. Cloud (Apollo|Tech|Cathedral)$", r"\1", name.strip())
    return re.sub(r"\s*/\s*", "-", re.sub(r" Area$", "", name))


# A team two schools share that the schedules name for one of them: ROCORI's gymnasts compete as Albany, so ROCORI's
# page and card said only Albany (Jesse, 2027-01-01; BP app game-card 54). By the name they write and the sport; its
# row is that name as a slug (rocori-albany), and its members' activities name it as their `coop`. An id made from
# the schedule's own name (source_uid) keeps it.
SHARED_TEAMS = {("Albany", "Gymnastics"): "ROCORI-Albany"}


def sport_team(name, sport):
    """The team that plays this sport under this name: its short name, or the shared team it stands for."""
    name = short_team(name)
    return SHARED_TEAMS.get((name, sport), name)


def school_id(team):
    """A school's row in public.teams, from the name the league gives its team."""
    return re.sub(r"[^a-z0-9]+", "-", short_team(team).lower().replace("'", "")).strip("-")


def league_listings(rows, sports, entry, src, today):
    """One school's rows, every sport's whole season, as listings in the next four weeks.
    A game is numbered by which meeting of the two teams it is in that sport's season, so
    it keeps its id when it moves to another day."""
    out, met = [], {}
    team = src.get("team") or entry["_name"]
    venue = lambda r: RENAMED.get((r.get("location") or "").strip(), (r.get("location") or "").strip())
    for r in sorted(rows, key=lambda r: (datetime.strptime(r["event_date"], "%m/%d/%Y"), r["event_time"])):
        a = r["mshsl_activity_id"]
        if a not in sports:
            continue
        day = datetime.strptime(r["event_date"], "%m/%d/%Y").date()
        mine, other = (r.get("school_name") or "").strip() or team, (r.get("opponent") or "").strip()
        named = bool(NAMED.search(other) or DUALS.search(other))
        n = None
        if not named and not {mine.lower(), other.lower()} & PLACEHOLDERS:
            pair = (a, frozenset((mine.lower(), other.lower())))
            n = met[pair] = met.get(pair, 0) + 1
        if not today <= day <= today + timedelta(GAME_DAYS):
            continue
        family, words, *_ = sports[a]
        out.append({"lister": entry["_name"], "school": src.get("team"), "page": src["url"], "activity": a, "family": family,
                    "sport": words, "day": day, "time": r["event_time"].strip(), "team": mine,
                    "opponent": other, "named": named, "venue": venue(r), "n": n})
    return out


def league_start(day, clock_text):
    """The league writes "7:00 PM"; "12:00 AM" is its no-time-yet."""
    if clock_text in ("", "12:00 AM"):
        return day.isoformat(), True
    t = datetime.strptime(clock_text, "%I:%M %p").time()
    return datetime.combine(day, t, LOCAL).isoformat(), False


def games(listings, today):
    """Every school's listings -> one judged item per game, meet or tournament day, and what
    was left out. A school's list also holds the other teams' games at a tournament it is in: a game's host is the
    venue's school when it plays, else one that does, and its link is a page of one that plays (watch-every-place 77, 83).
    The same game from both teams (date, sport, venue and the two teams) is one Event; a meet, or a day of tournament pool matches (three or more rows for one school), is
    one Event per sport, venue and day. Kept only at a venue within 20 miles (NEARBY).
    A meet is for its schools' followers, as a game is for its teams' (BP app town-feed 93, 95; Jesse,
    2026-12-18): it carries the host's team, and every school read here that lists it (`meet_teams`), which a
    follow matches. A playoff meet (PLAYOFF) stays everyone's, and so does a meet whose host is no school read
    here, which nobody could follow."""
    left = {"outside": 0, "waiting": 0, "lower": 0, "unplaced": set()}
    kept = []
    # "Dual" beside the school's own varsity row there that day is that game: Royalton and Kimball, Jan 12 (town-feed 94).
    spot = lambda l: (l["lister"], l["day"], l["activity"], l["venue"])
    played = {spot(l) for l in listings if not DUALS.fullmatch(l["opponent"]) and not LOWER.search(l["opponent"])}
    for l in listings:
        if DUALS.fullmatch(l["opponent"]) and spot(l) in played:
            continue
        if LOWER.search(l["opponent"]) and not VARSITY.search(l["opponent"]):
            left["lower"] += 1
        elif l["venue"] not in NEARBY:
            left["outside"] += 1
            if l["venue"].lower() not in PLACEHOLDERS:
                left["unplaced"].add(l["venue"])
        elif not l["named"] and (l["n"] is None or UNDECIDED.search(l["opponent"])):
            left["waiting"] += 1  # a playoff game with no opponent yet waits until it has one
        else:
            kept.append(l)
    # A school's own team in a sport is the one in more than half its rows, its co-op's included
    # ("River Lakes" for Albany, which the league may list second, as at River Lakes Arena).
    rows = Counter((l["lister"], l["activity"]) for l in listings)
    named = Counter((l["lister"], l["activity"], n) for l in listings for n in {l["team"], l["opponent"]})
    # Each school's row in public.teams, from the name the league gives its team: "Kimball Area" is kimball.
    school_team = {l["lister"]: school_id(l["school"]) for l in listings if l.get("school")}
    busy = {}
    for l in kept:
        k = (l["lister"], l["day"], l["activity"], l["venue"])
        busy[k] = busy.get(k, 0) + 1
    groups = {}
    for l in kept:
        meet = l["named"] or busy[(l["lister"], l["day"], l["activity"], l["venue"])] >= 3
        key = (("meet", l["family"]) if meet else ("game", l["activity"], frozenset((l["team"], l["opponent"])))) \
            + (l["day"], l["venue"])
        groups.setdefault(key, []).append(l)

    items = []
    for key, ls in groups.items():
        town, home = NEARBY[ls[0]["venue"]]
        mark = {}
        own = [l for l in ls if l["lister"] == home]
        first = (own or sorted(ls, key=lambda l: l["lister"]))[0]
        host, page = home or first["lister"], first["page"]  # a meet's; a game's is a team's that plays, below
        if key[0] == "meet":
            name = next((l["opponent"] for l in sorted(ls, key=lambda l: (not l["named"], l["lister"]))
                         if l["named"]), f"{short_team(first['team'])} {first['sport']} Tournament")
            if not re.search(rf"\b({re.escape(first['family'].split()[0])}|swim|dive|diving|ski|xc|cc)\b", name, re.I):
                if re.search(r"\b(Meet|Invite|Invitational)\b", name):
                    name = re.sub(r"\b(Meet|Invite|Invitational)\b", lambda m: f"{first['family']} {m[1]}", name, count=1)
                elif DUALS.fullmatch(name) or name.lower() in BOUND_GENERIC:
                    # A name that is only the kind of meet reads as Bound's does, its sport in front: "Wrestling Dual",
                    # not "Dual: Wrestling", which was renamed by hand on 2026-12-22 (BP app town data loop 515).
                    name = f"{first['family']} {name}"
                else:
                    name = f"{name}: {first['sport']}"
            title, uid = name, f"mshsl:meet:{first['family'].lower()}:{first['day']}:{first['venue'].lower()}"
            game = about = None
            if host in school_team and not PLAYOFF.search(title):
                # Its sport too, as a school's own calendar names it ("Boys Hockey"), so a follower of that one team of
                # the school sees it, and the school's own copy of the meet is known as the same one (town-feed 95).
                sports = {l["sport"] for l in ls}
                mark = {"followers_only": True, "activity_team": school_team[host],
                        "activity_name": sports.pop() if len(sports) == 1 else first["family"],
                        "meet_teams": sorted({school_team[host]} | {school_team[l["lister"]] for l in ls
                                                                    if l["lister"] in school_team})}
            when = min(ls, key=lambda l: league_start(l["day"], l["time"])[::-1])  # timed first, earliest
        else:
            pair, act = (first["team"], first["opponent"]), first["activity"]
            # One game alone can't show whose team it is.
            mine = lambda lister: [n for n, t in enumerate(pair) if named[(lister, act, t)] * 2 > rows[(lister, act)] > 1]
            # The venue's school hosts only a game it plays in, and then goes first: a section game on a
            # third school's ground has no host. On ground that is no school's, the host line is the lister's.
            hosts = ([n for n, t in enumerate(pair) if plays_for(t, home)] or (mine(home) if own else [])) if home else []
            us, them = pair[::-1] if hosts == [1] else pair
            teams = [sport_team(us, first["sport"]), sport_team(them, first["sport"])]
            play = ours(teams)
            theirs = [l for l in sorted(ls, key=lambda l: l["lister"]) if l["lister"] in [e["_name"] for e in play]]
            # A gym lent to two other schools hosts nothing: ROCORI vs St. Croix Prep in Guild Hall showed St. John's
            # Prep's logo (Jesse, 2026-12-29, BP app watch-every-place 83).
            gym = home if hosts or home in [e["_name"] for e in play] else None
            host = gym or first["lister"]
            if theirs and first not in theirs:
                host, page = gym or theirs[0]["lister"], theirs[0]["page"]
            elif play and not theirs and not mine(first["lister"]):  # only a third school's list holds it
                host, page = gym or play[0]["_name"], next(
                    (s["url"] for s in play[0]["sources"] if s.get("reader") == "mshsl"), page)
            title = game_title(teams, first["sport"])
            about = game_about("Varsity", first["sport"], teams[0], teams[1], hosted=len(hosts) == 1)
            game = {"sport": first["sport"], "teams": teams}
            pair = "|".join(sorted(t.lower() for t in (first["team"], first["opponent"])))
            uid, when = f"mshsl:{first['activity']}:{pair}:{first['n']}", first
        start, all_day = league_start(when["day"], when["time"])
        items.append({"kind": "event", "title": title, "start": start, "end": None, "all_day": all_day,
                      "place": first["venue"], "town": town, "area": "game", "source_name": host,
                      "source_url": page, "source_uid": uid, "trust": "official", "sure": True,
                      "size": "notable" if PLAYOFF.search(title) else "everyday", "interest": "watch_sports",
                      "blurb": about, **({"game": game} if game else {}), **mark})
    return sorted(items, key=lambda i: (i["start"], i["title"])), left


# The league answers most calls in half a second, but about one in six hangs or comes back 502:
# on 2026-10-25 six of twelve schools failed, from the cloud and from the Mac alike. One school
# failing keeps every school's called-off games up that morning (read_all's schedule line), so
# each call gets three more tries, a while apart. A hang is given up after 8 seconds, not
# run.py's 20: with 20, the retries made a read of the schools 11 to 18 minutes. A hanging call
# costs about two minutes with its tries (fetch's own retry doubles each), and a school makes 8 to
# 10 calls, so in prepare's timed parts a school's calls stop 150 s past the part's end and the
# school is read whole in the next part: no part passes the cloud's 10 minutes.
LEAGUE_WAITS = (3, 10, 20)
LEAGUE_TIMEOUT = 8
PART_STOP = None  # the timed part's end, set by read_all


class LeftForNextPart(Exception):
    pass


def league_fetch(url, wait=sleep):
    for pause in (*LEAGUE_WAITS, None):
        if late(PART_STOP, 150):
            raise LeftForNextPart(url)
        try:
            return fetch(url, timeout=LEAGUE_TIMEOUT)[1]
        except urllib.error.HTTPError as ex:
            if ex.code < 500 or pause is None:
                raise
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            if pause is None:
                raise
        wait(pause)


def read_league(src, entry, today):
    """One school's listings: its page (for its sports and their seasons), then each sport in
    season, the whole season, so a game keeps its number. games() turns them into items."""
    sports = league_sports(league_fetch(src["url"]), today)
    rows = []
    for a, (_, _, start, end) in sports.items():
        rows += json.loads(league_fetch(f"{LEAGUE}/api/team-data/schedule/{src['league_id']}/varsity/{a}"
                                        f"?start_date={start}&end_date={end}"))
    return [{"listing": l} for l in league_listings(rows, sports, entry, src, today)]


# Bound: a school's activities calendar ---------------------------------------------------

# Bound (gobound.com) posts every activity of seven nearby schools (BP app school-activities, ticket 05).
# Its iCal export carries each event's activity in fields of its own (X-BND-ACTIVITYKEY "volleyball",
# -ACTIVITYNAME "Volleyball, Girls", -ACTIVITYLEVEL "Varsity", -ACTIVITYSEX), the venue's GEO and
# STATUS:CANCELLED; the calendar page itself 403s a headless browser (REA, 2026-10-25).
# Varsity games keep coming from the league reader; Bound adds the plays, concerts and clubs, and the
# levels a source names in `game_levels` (Kennedy's "Middle School") as games (Jesse, 2026-10-25).
# Everything else is kept for followers only (JV, C, B and middle school games, away games, banquets):
# "most of them will only be seen if people are following that exact activity" (Jesse, 2026-10-25;
# BP app school-activities 03). Each carries its school and Bound's activity name.
BOUND_ARTS = {"band", "jazzband", "choir", "orchestra", "theatre", "drama", "speech", "knowledgebowl", "robotics",
              "math", "studentcouncil"}
# An event with no activity is a school's own: kept when it is a show people go to, never a ticket pass.
BOUND_SHOW = re.compile(r"\b(play|musical|concert|orchestra|band|choir|theat(er|re)|art club|art show)\b", re.I)
BOUND_PASS = re.compile(r"\b(pass|practice|tryouts?)\b", re.I)
# The level Bound adds to a title: "(Varsity)", "(Middle School)", "(High School Choir)".
BOUND_LEVEL = re.compile(r"\s*\((varsity|jv|junior varsity|middle school|high school[^)]*|c|b)\)$", re.I)
BOUND_TEAMS = {"Kennedy Community MS": "Kennedy"}
# A lower level as its title says it: "Apollo Girls Volleyball vs Brainerd · JV". A school's second
# C team plays beside its first, same time and gym, so its title says so (2026-10-29: 14 pairs).
BOUND_LEVEL_WORDS = {"Junior Varsity": "JV", "JV": "JV", "C": "C-squad", "C2": "C2-squad", "C Team": "C-squad",
                     "B": "B-squad", "Middle School": "Middle school", "MS": "Middle school"}
# The adapted sports' divisions, not levels: the title keeps them, and a card wouldn't say what they mean.
CARD_SAYS_NO_LEVEL = {"CI", "PI"}
# A level that only says who plays ("Girls Varsity", "Boys MS"), posted where a meet's name goes.
BOUND_WHO = re.compile(r"(girls|boys)\s+(varsity|jv|ms|c|b)", re.I)
BOUND_MEET = re.compile(r"wrestl|swim|diving|cross country|track|gymnast|ski|golf|dance", re.I)
# A name that says only what kind of meet it is ("Competition", "Triangular") gets its activity in front.
BOUND_GENERIC = {"competition", "meet", "invitational", "invite", "triangular", "quad", "tri", "tournament", "scrimmage"}
# A meet's name that lacks its sport ("Section Championship"; Jesse, 2026-11-04): the sport goes before the
# word saying what kind of meet it is, else after the name.
BOUND_SAID = re.compile(r"wrestl|swim|div(e|ing)|cross country|track|gymnast|\bski|nordic|golf|dance|kick|hockey|"
                        r"basketball|soccer|football|baseball|softball|volleyball|tennis|lacrosse|bowling|trap|clay|\bsports\b", re.I)
BOUND_KIND = re.compile(r" (invite|invitational|championships?|tournament|classic|jamboree|showcase|tri|quad|duals|"
                        r"duels|open|sprints|meet|scrimmages?|banquet|meeting)( \d{4})?$", re.I)
# Bound joins a school and its room, and the two often repeat: "ROCORI High School High School Gym".
BOUND_DOUBLED = re.compile(r"\b((?:[\w.'-]+ ){0,2}[\w.'-]+) \1\b", re.I)
HOME = (45.5647, -94.3183)  # St. Joseph


def miles(a, b):
    (la1, lo1), (la2, lo2) = [(math.radians(x), math.radians(y)) for x, y in (a, b)]
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 7918 * math.asin(math.sqrt(h))


def bound_sport(name):
    """Bound's "Soccer, Boys" as the league's words, "Boys Soccer"; a one-gender sport bare."""
    family, _, sex = name.partition(", ")
    family = SPORT_WORDS.get(family, family)
    return f"{sex} {family}" if sex in ("Boys", "Girls") and family not in ONE_GENDER else family


def bound_with_sport(name, activity):
    """A meet's own name with its sport in it. No boys or girls: a meet is often both."""
    family = re.sub(r"^(girls|boys|ms coed) ", "", activity.partition(", ")[0], flags=re.I)
    family = SPORT_WORDS.get(family, family)
    if not family or BOUND_SAID.search(name):
        return name
    kind = BOUND_KIND.search(name)
    return f"{name[:kind.start()]} {family}{kind[0]}" if kind else f"{name} {family}"


def bound_meet_title(name, activity, level):
    """A meet's title, saying its level as a game's does: "Albany Dance Invitational · JV", "Mora Wrestling
    Invitational · Girls"; varsity, a level it doesn't know and a word the name already has say nothing. Two levels of
    one meet are two cards, each saying its own (BP app loopholes 11; Jesse, 2026-11-05). Cathedral's dance levels
    name the routine first: "High Kick JV", "Jazz V"."""
    title = bound_with_sport(name, activity)
    who = BOUND_WHO.fullmatch(level.strip())
    rank = who[2] if who else re.sub(r"^(high kick|jazz) ", "", level.strip(), flags=re.I)
    rank = BOUND_LEVEL_WORDS.get(rank.upper() if len(rank) <= 2 else rank.title(), "")
    have = set(re.findall(r"[a-z0-9-]+", title.lower()))
    if {"junior", "varsity"} <= have:
        have.add("jv")
    said = [w for w in (who[1].title() if who else "", LEVEL_SHORT.get(rank, rank)) if w and w.lower() not in have]
    return f"{title} · {' '.join(said)}" if said else title


def bound_team(entry):
    """The school's row in public.teams: "Apollo High School" is apollo, "Kennedy Community School" kennedy."""
    return re.sub(r"[^a-z0-9]+", "-", re.sub(r" (High|Community) School$", "", entry["_name"]).lower()).strip("-")


def league_team(entry):
    """The school's row in public.teams, from its league name where it has one: "Kimball Area" is kimball."""
    team = next((s["team"] for s in entry.get("sources") or [] if s.get("reader") == "mshsl"), None)
    return school_id(team) if team else bound_team(entry)


def bound_items(text, entry, src, today):
    out, games, levels = [], [], set(src.get("game_levels") or ())
    for ev in parse_ics(text):
        get = lambda k: unescape(ev.get(k, ("", ""))[1])
        title, key, level = get("SUMMARY"), get("X-BND-ACTIVITYKEY"), get("X-BND-ACTIVITYLEVEL")
        title = re.sub(r"\s*\(time tba\)$", "", title, flags=re.I)  # the missing start is already missing
        geo = re.fullmatch(r"(-?[\d.]+);(-?[\d.]+)", ev.get("GEO", ("", ""))[1].strip())
        if "DTSTART" not in ev or "UID" not in ev or get("STATUS").upper() == "CANCELLED" or BOUND_PASS.search(title):
            continue
        # No venue to measure: as far as an away game.
        far = not geo or miles(HOME, (float(geo[1]), float(geo[2]))) > 20
        start, all_day = when(ev["DTSTART"])
        if not ahead(start if all_day else start.date(), today):
            continue
        uid, place = f"bound:{ev['UID'][1].strip()}", BOUND_DOUBLED.sub(r"\1", get("LOCATION"))
        # Bound writes the level it shows in brackets even when its level field is empty ("Robotics: Competition
        # (Robotics)", its DESCRIPTION "Robotics Robotics - Competition"): not part of the name.
        shown = level or next((b for b in re.findall(r"\(([^()]+)\)$", title) if get("DESCRIPTION").startswith(f"{b} ")), "")
        name = BOUND_LEVEL.sub("", re.sub(rf"\s*\({re.escape(shown)}\)$", "", title) if shown else title)
        # Bound cuts a long title off mid-word: "vs South Junior High (Mid".
        name = re.sub(r"\s*\([^)]*$", "", name)
        name = name.split(": ", 1)[1].strip() if ": " in name and key else "" if key and name.endswith(":") else name
        # A show has no opponent: "Theatre: vs St. Cloud Cathedral (Winter Show)" is a show named by its level.
        if not re.sub(r"\bvs\b", "", name).strip() or (key in BOUND_ARTS and re.match(r"vs\b", name)):
            # Posted with no name ("Choir:  vs"): a show's level may be its name ("Fall Show"), else skip
            # it. A team sport's is a game with no opponent yet. A meet sport's level says only who goes:
            # a meet of many schools (Sartell's "Girls Varsity" wrestling, Dec 18-19: eight schools on
            # its Bound page; Jesse, 2026-10-29).
            level = level or shown  # Bound's brackets with its level field empty: "Theatre:  vs  (Musical)" (62)
            who = BOUND_WHO.fullmatch(level.strip())
            if who and BOUND_MEET.search(get("X-BND-ACTIVITYNAME")):
                sport = bound_sport(get("X-BND-ACTIVITYNAME"))
                sex = "" if who[1].lower() in sport.lower() else f"{who[1].title()} "
                school = short_team(re.sub(r" (High|Community) School$", "", entry["_name"]))
                rank = BOUND_LEVEL_WORDS.get(who[2].upper() if len(who[2]) <= 2 else who[2].title())
                name = f"{school} {sex}{sport} Meet" + (f" · {LEVEL_SHORT.get(rank, rank)}" if rank else "")
            elif not level or key not in BOUND_ARTS or BOUND_LEVEL.fullmatch(f" ({level})"):
                continue
            else:
                # A show named only by its kind says whose it is: "Cathedral Musical" (Jesse, 2026-11-30).
                name = f"{short_team(re.sub(r' (High|Community) School$', '', entry['_name']))} {level}" \
                    if level.lower() in ("musical", "play") else level
        name = re.sub(r"^.*\bpresents:\s*", "", name, flags=re.I)  # "Apollo Theater Presents: The SpongeBob Musical"
        quoted = re.search(r'"([^"]+)"', name)
        if quoted and len(name) > 40:  # 'SRRHS Fall Musical, "Disney, The Little Mermaid"': the show's own name
            name = re.sub(r"^Disney,\s*", "", quoted[1])
        if key and name.lower() in BOUND_GENERIC and get("X-BND-ACTIVITYNAME"):
            name = f"{bound_sport(get('X-BND-ACTIVITYNAME'))} {name}"
        if key and re.search(r"\svs$", name):
            continue  # "River Lakes vs" at West Fargo (Dec 29): a tournament game whose opponent isn't named yet
        start_at = start.isoformat()
        # Bound posts a concert, a show or a club's day with no activity ("HS Fall Band Concert"): its title names it, as
        # a school calendar's does (BP app school-search 07).
        mark = dict(activity_team=bound_team(entry),
                    activity_name=get("X-BND-ACTIVITYNAME") or calendar_activity(title, entry).get("activity_name"),
                    source_url=page_url(ev, src["url"]), source_uid=uid)
        if key in BOUND_ARTS or (not key and BOUND_SHOW.search(title)):
            # A meet of two schools names its activity, the home school first, as a game does: "North Branch vs Sartell"
            # read as a game (watch-every-place 50).
            if " vs " in name and get("X-BND-ACTIVITYNAME"):
                away, home = name.split(" vs ", 1)
                name = f"{home} {get('X-BND-ACTIVITYNAME')} vs {away}"
            # A middle school's show or meet says so, as its games do: the title is all the tagger reads (53).
            if re.match(r"middle school\b", get("DESCRIPTION"), re.I) and not re.search(r"\b(ms|middle school)\b", name, re.I):
                name = re.sub(r"(\s*\([^()]*\))?$", lambda m: f" · MS{m[0]}", name, count=1)
            out.append(judged(entry, src, title=name, start=start_at, all_day=all_day, place=place,
                              followers_only=far or bool(SCHOOL_ONLY.search(title)),
                              same=(start_at, key or name, level, place[:25]), **mark))
        elif key and " vs " in name:
            # Bound leaves its level field empty at times and says a lower level only in the DESCRIPTION, "Junior
            # Varsity Basketball, Girls - Albany vs Sartell" (CSB's holiday tournament on Cathedral's calendar, Dec 30;
            # BP app town data loop, ledger row 305). Varsity stays unsaid there: the league's rule below is for a field.
            said = re.match(rf"(.+?) {re.escape(get('X-BND-ACTIVITYNAME'))} - ", get("DESCRIPTION")) \
                if get("X-BND-ACTIVITYNAME") else None
            level = level or (said[1] if said and said[1] in BOUND_LEVEL_WORDS else "")
            if level == "Varsity" and not far:
                continue  # the league's
            # Bound names the visitors first ("Brainerd vs St. Cloud Apollo" at Apollo); a title and a game
            # card put the home team first, as the league's do.
            # Its own brackets stay out of a name: "St. Cloud Tech (Varsity) (Time TBA) vs Osseo".
            sport = bound_sport(get("X-BND-ACTIVITYNAME"))
            away, home = [BOUND_TEAMS.get(t, sport_team(t, sport)) for t in
                          (re.sub(r"\s*\([^)]*\)?", "", n).strip() for n in name.split(" vs ", 1))]
            if {away.lower(), home.lower()} & PLACEHOLDERS or UNDECIDED.search(name):
                continue  # an opponent not named yet
            words = "" if level == "Varsity" else BOUND_LEVEL_WORDS.get(level, level)
            game = judged(entry, src, title="", start=start_at, all_day=all_day, place=place,
                          area="announced" if far else "game", interest="watch_sports",
                          blurb=game_about(level and (words or "Varsity"), sport, home, away, hosted=any(
                              re.search(rf"\b{re.escape(n)}\b", place, re.I) for n in {home, *home.split("-")})),
                          followers_only=far or level not in levels,
                          game={"sport": sport, "teams": [home, away]}, same=(start_at, key, level, place[:25]), **mark)
            out.append(game)
            games.append((game, words))
        elif key:
            # A banquet, a meeting: for those following its activity or school. The school's own days
            # with no activity ("No School", "Mass", "Conferences") stay out.
            out.append(judged(entry, src, title=bound_meet_title(name, get("X-BND-ACTIVITYNAME"), level or shown), start=start_at,
                              all_day=all_day, place=place, followers_only=True,
                              same=(start_at, key or name, level or shown, place[:25]), **mark))
    # Bound posts a JV game as varsity at times: two varsity games of one activity between the same two schools on one
    # day, the earlier is the JV (BP app data-audit 05, GM-05: St. Cloud at Roseau on Jan 9, 11 AM and 1 PM; the league
    # lists the 1 PM game alone). Not baseball or softball, whose doubleheaders are two varsity games.
    # One game day under two of Bound's names ("Hockey, Boys" at 11 AM, "Boys Hockey" at 1 PM: Roseau, Jan 9) is one pair.
    pair_day = lambda g: (g["game"]["sport"], frozenset(g["game"]["teams"]), g["start"][:10])
    varsity = [g for g, words in games if g["same"][2] == "Varsity" and not re.search(r"baseball|softball", g["activity_name"], re.I)]
    last = {}
    for g in varsity:
        last[pair_day(g)] = max(last.get(pair_day(g), ""), g["start"])
    for n, (g, words) in enumerate(games):
        if g in varsity and g["start"] < last[pair_day(g)]:
            g["blurb"] = "JV" + g["blurb"].removeprefix("Varsity")
            games[n] = (g, "JV")
    # Two games at one level between the same two schools on one day are two teams of that level, back to back: the
    # later says so, "7th Grade, Game 2" (BP app data-audit 05, GM-09: Sartell's 7th grade girls and Willmar, Dec 8).
    count = Counter()
    for n, (g, words) in sorted(enumerate(games), key=lambda x: x[1][0]["start"]):
        if words:
            count[(*pair_day(g), words)] += 1
            if count[(*pair_day(g), words)] > 1:
                games[n] = (g, f"{words}, Game {count[(*pair_day(g), words)]}")
    listed = Counter(i.get("activity_name") for i in out)
    sides = Counter(k for g, _ in games for k in (g["activity_name"], *((g["activity_name"], t) for t in g["game"]["teams"])))
    for g, words in games:
        g["title"] = game_title(g["game"]["teams"], g["game"]["sport"], words)
        # The white card says only its sport, so the sport says the level (Jesse, 2026-11-05, game-card 16): five
        # games between two schools in one night read alike otherwise. private.sport_base leaves it out.
        if words and words not in CARD_SAYS_NO_LEVEL and not g["game"]["sport"].startswith("MS "):
            g["game"]["sport"] += f" · {LEVEL_SHORT.get(words, words)}"
        # A tournament's game between two other schools is on this calendar too. Its host is a school of ours that plays
        # in it, in this school's own gym too (BP app watch-every-place 77 and 83: Cathedral hosted Montevideo vs Sauk
        # Rapids at St. Cloud State, Apollo Royalton vs Sauk Rapids in its gym).
        # A team in more than half its games of a sport is this school's own under another name: ROCORI's gymnasts are
        # Albany's, and Cathedral's skiers race one dual meet as Sartell. A sport on its calendar once shows no team of its own.
        play, act = ours(g["game"]["teams"]), g["activity_name"]
        if play and entry["_name"] not in [e["_name"] for e in play] and not any(
                listed[act] > 1 and sides[(act, t)] * 2 > sides[act] for t in g["game"]["teams"]):
            host = next((e for e in play if any(s.get("reader") == "gobound" for s in e["sources"])), play[0])
            g.update(source_name=host["_name"], activity_team=league_team(host), lent=True)
    # Bound lists all that is held at St. Cloud State on Cathedral's calendar, whoever plays: a meet there is posted by
    # another school that lists it, where one does (one_each; BP app watch-every-place 98: Sartell's Knowledge Bowl
    # "Subregions" and "Regions" showed as Cathedral's). A game's host is settled above.
    if entry["_name"] == "Cathedral High School":
        for i in out:
            if "game" not in i and i["place"].startswith("St Cloud State University"):
                i["lent"] = True
    # The whole schedule was read: an event of this school's gone from it was called off. A schedule
    # with nothing on it is a feed that came back empty, not a school that called off everything.
    if not out:
        return out
    return out + [{"kind": "schedule", "uid_prefix": "bound:", "from": today.isoformat(),
                   "through": (today + timedelta(DAYS_AHEAD)).isoformat(), "sources": [entry["_name"]]}]


def one_each(items):
    """Bound lists a shared event on every school in it (the conference jazz festival on five), and a
    meet once per school entered: one Event each, by its id or its start, activity and venue, posted by
    the school whose venue it is, else by a school that plays in it before one that only lists it (`lent`: bound_items,
    BP app watch-every-place 77). A town team's game on both teams' pages is one Event, the home team's.
    The copy not kept rides along in `joined`: when it is the one already listed, the writer keeps that one (BP app
    data-audit 05: Cathedral's "Conference Kick" and Bound's "Granite Ridge" are one meet under two ids)."""
    keep, seen, borrowed = [], {}, set()
    for it in items:
        same, home, lent = it.pop("same", None), it.pop("home", False), it.pop("lent", False)
        if same is None:
            keep.append(it)
            continue
        same = tuple(same)  # a list once read back from a timed part's file
        k = seen.get(it["source_uid"], seen.get(same))  # never `or`: the first item's place in the list is 0
        if k is None:
            seen[it["source_uid"]] = seen[same] = len(keep)
            if lent:
                borrowed.add(len(keep))
            keep.append(it)
            continue
        if k in borrowed and not lent or home or short_team(it["source_name"].replace(" High School", "")).split()[0].lower() in it["place"].lower():
            keep[k], it = it, keep[k]  # the school whose venue it is hosts it; a town team its home game
            borrowed.discard(k)
        kept = keep[k]
        kept["joined"] = [*kept.get("joined", ()), *it.pop("joined", ()), *([it] if it["source_uid"] != kept["source_uid"] else [])]
    return keep


def read_bound(src, entry, today):
    # Bound's robots.txt keeps crawlers off /*/calendar*, so our fetch is refused and Firecrawl reads the
    # feed raw (run.py's read_page; Jesse, 2026-10-25: "fire crawl"). Seven a morning, of the run's 30.
    return bound_items(read_page(src["url"], "ical")[1], entry, src, today)


# The diocesan paper ----------------------------------------------------------------------

# The Central Minnesota Catholic lists parish events across the diocese (The Events Calendar's iCal, its next 30). Only
# those within 20 miles of St. Joseph come in, as the league's and Bound's games do (BP app nothing-scheduled 02): by
# the map point, else by the town the address names. Never by the title's "— Town": "Our Sacred Universe Story — Little
# Falls" is at the Franciscan Welcoming House in St. Cloud. The towns, the place line and Online: where.py.
# The paper ends each title with its town and its name for the venue: "Breakfast — St. Joseph, Church of St. Joseph".
PAPER_ENDING = re.compile(r"\s+—\s+([^—]*)$")
# Who puts it on, in its description: "St. Joseph • Knights of Columbus hosts breakfast", "the Poor Clares of Sauk Rapids
# invite you", "St. Anne’s Christian Women of Luxemburg (St. Wendelin’s Parish) will be hosting".
HOSTED = re.compile(r"(?:^|[.,•–—]\s+|\bwhy\s+)(?:[Tt]he\s+)?([A-Z][\w'’.&-]*(?:\s+(?:(?:of|the|and|&|for)\s+)*(?:[A-Z][\w'’.&-]*|\d+(?:\.\d+)?\b))*)"
                    r"(?:\s+\([^)]*\))?\s+(?:hosts?|is hosting|are hosting|will (?:be )?host(?:ing)?|invites?|presents?)\b")


def diocese_items(text, entry, src, today):
    """The nearby, in-person Events, each once: a series (one page, a sitting a date) shows at its next sitting, and a
    drop-off open 4 hours or more on days a week apart or closer (Toys for Tots, weekdays 9 to 4) is one Event to its
    last day, as the campus calendar's shows are. The host is who the description says hosts it, else the paper's name
    for the venue."""
    series = {}
    get = lambda ev, k: unescape(ev.get(k, ("", ""))[1])  # noqa: E731
    for ev in parse_ics(text):
        if "DTSTART" not in ev or "UID" not in ev:
            continue
        where, geo = get(ev, "LOCATION"), re.fullmatch(r"(-?[\d.]+);(-?[\d.]+)", ev.get("GEO", ("", ""))[1].strip())
        near = miles(HOME, (float(geo[1]), float(geo[2]))) <= 20 if geo else town_of(where) in NEAR_TOWNS
        start, all_day = when(ev["DTSTART"])
        if near and not IN_PERSON_NOT.search(f"{get(ev, 'SUMMARY')} {where}") and ahead(start if all_day else start.date(), today):
            url = page_url(ev, src["url"])
            series.setdefault(re.sub(r"\d{4}-\d\d-\d\d/?$", "", url), []).append((start, all_day, ev, url))
    out = []
    for page, sittings in series.items():
        start, all_day, ev, url = sittings[0]
        end = when(ev["DTEND"])[0] if "DTEND" in ev and not all_day else None
        uid = ev["UID"][1].strip()
        # A run's last day (or its first, at the feed's edge) is its one sitting in the feed: still the run's Event,
        # never a second card that day. Only a series' dated sitting takes a run's id: a one-off long day (the
        # monastery's retreat) keeps its own, since a run's id never merges into another host's copy.
        if url != page and all(not a and "DTEND" in e and when(e["DTEND"])[0] - s >= SHOW_SITTING
                               for s, a, e, _ in sittings):
            days_apart = [b[0] - a[0] for a, b in zip(sittings, sittings[1:])]
            if not days_apart or min(days_apart) <= timedelta(7):
                uid = f"run:{page}"
                end = sittings[-1][0].date() if days_apart else end
        title, about = get(ev, "SUMMARY"), said(get(ev, "DESCRIPTION"))
        ending, host = PAPER_ENDING.search(title), HOSTED.search(about or "")
        place, town = venue_of(get(ev, "LOCATION"))
        out.append(judged(entry, src, kind="news" if is_news(title, all_day) else "event", title=PAPER_ENDING.sub("", title),
                          start=start.isoformat(), end=end and end.isoformat(), all_day=all_day, place=place,
                          town=town, blurb=about, source_url=url, source_uid=uid,
                          source_name=(host and host[1]) or (ending and ending[1].partition(", ")[2]) or entry["_name"]))
    return sorted(out, key=lambda i: i["start"])


def read_diocese(src, entry, today):
    return diocese_items(fetch(src["url"])[1], entry, src, today)


# Rec1: a city's registration catalog ------------------------------------------------------

REC1_KEY = re.compile(r'data-page-data="([^"]+)"')
REC1_NO_PLACE = {"location tbd", "multiple", "tbd", "tba"}
WEEKDAYS = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]


def rec1_clock(text):
    """"7pm", "9:30am" as (hour, minute), else None."""
    m = re.fullmatch(r"(\d{1,2})(?::(\d\d))?\s*([ap])m", (text or "").strip().lower())
    if not m:
        return None
    hour = int(m.group(1)) % 12 + (12 if m.group(3) == "p" else 0)
    return hour, int(m.group(2) or 0)


REC1_OFF = re.compile(r"(\d\d?)/(\d\d?)(?:/\d+)?(?:\s*(?:-|–|to|through)\s*(\d\d?)/(\d\d?)(?:/\d+)?)?")


REC1_RANGE = re.compile(r"\s*\d\d?/\d\d?(?:/\d+)?\s*-\s*\d\d?/\d\d?(?:/\d+)?\s*(?:\(\s*excluding\b([^)]*)\)\s*)?", re.I)


def rec1_off(info):
    """The days a run's own details leave out, as ((month, day), (month, day)) from and through: "11/12-12/10 (Excluding
    11/26)" (BP app watch-every-place 47). None for an answer in any other form, a day worked out past it being a guess: no
    range, other words, or words after the dates in its schedule that the range doesn't have. One day is all that has been
    seen, so a list and a range are read as anyone would write them."""
    said = REC1_RANGE.fullmatch(info.get("Date Range") or "")
    if not said or not said[1] and re.search(r"\d\s*\(", info.get("Schedule Details") or ""):
        return None
    if re.sub(r"[\s,;&]|\band\b", "", REC1_OFF.sub("", said[1] or "")):
        return None
    return [((int(a), int(b)), (int(c or a), int(d or b))) for a, b, c, d in REC1_OFF.findall(said[1] or "")] \
        or (None if said[1] is not None else [])


def rec1_next(dates, days, today, off=(), opened=None):
    """The program's next day from today: "12/11/26" is that day; "10/06-12/29" with days "Mon"
    is the next Monday in that run but the days it leaves out (`off`, rec1_off's). None when it has no dates yet ("Open
    TBD") or is over. The catalog gives a run no year: it is the first run not over when its sign-ups `opened` (BP app
    watch-every-place 48: last fall's Pilates, left in the catalog, was a Monday class here for a month)."""
    one = re.fullmatch(r"(\d\d)/(\d\d)/(\d\d)", dates or "")
    if one:
        day = date(2000 + int(one.group(3)), int(one.group(1)), int(one.group(2)))
        return day if day >= today else None
    run = re.fullmatch(r"(\d\d)/(\d\d)-(\d\d)/(\d\d)", dates or "")
    if not run:
        return None
    m1, d1, m2, d2 = map(int, run.groups())
    over_year = (m2, d2) < (m1, d1)
    if opened:
        first = next((date(y, m1, d1) for y in range(opened.year - 1, opened.year + 2)
                      if (y + over_year, m2, d2) >= (opened.year, opened.month, opened.day) and ((m1, d1) != (2, 29) or y % 4 == 0)), None)
        if not first:
            return None
    else:  # no sign-up day: guessed from today
        first = date(today.year, m1, d1)
        if first > today + timedelta(days=DAYS_AHEAD):
            first = date(today.year - 1, m1, d1)
    last = date(first.year + over_year, m2, d2)
    wanted = {WEEKDAYS.index(d[:3].lower()) for d in re.split(r"[,\s/]+", days or "") if d[:3].lower() in WEEKDAYS}
    day = max(first, today)
    while day <= last:
        md = (day.month, day.day)
        if (not wanted or day.weekday() in wanted) and not any(a <= md <= b if a <= b else md >= a or md <= b for a, b in off):
            return day
        day += timedelta(days=1)
    return None


def rec1_title(text, youth):
    """The session's own name; a youth program says so ("Volleyball" is the kids' league)."""
    title = re.sub(r"\s*\((youth|kids)\)", "", text, flags=re.I).strip()
    return f"Youth {title[0].lower()}{title[1:]}" if youth and not re.search(r"\b(youth|kids?)\b", title, re.I) else title


def rec1_dates(s):
    """A session's (dates, days) features: ("11/12-12/10", "Thu")."""
    f = {x["name"]: x["value"] for x in s.get("features") or []}
    return f.get("dates"), f.get("days")


# "Registration: Nov 2-Dec 3" (or "Dec 1-3"), the catalog's line for a session's sign-ups (BP app watch-every-place 51).
REC1_SIGNUP = re.compile(r"Registration:\s*(\w{3}) \d{1,2}\s*-\s*(?:(\w{3}) )?(\d{1,2})\b")


def rec1_signup_by(s, day):
    """The last day to sign up for a session on `day`, as its catalog line says it ("Registration: Nov 2-Dec 3"): the
    such date nearest `day`, as an ISO date; None when the catalog gives none."""
    m = next(filter(None, (REC1_SIGNUP.search(i) for i in s.get("basicInfo") or [])), None)
    if not m:
        return None
    try:
        month = datetime.strptime(m[2] or m[1], "%b").month
    except ValueError:
        return None
    # The year that puts it nearest the session: sign-ups can close after a class starts ("Nov 2-Dec 20" for Dec 8).
    days = []
    for year in (day.year - 1, day.year, day.year + 1):
        try:
            days.append(date(year, month, int(m[3])))
        except ValueError:  # Feb 29 outside a leap year
            continue
    return min(days, key=lambda d: abs(d - day)).isoformat() if days else None


def rec1_opened(s):
    """The day a session's sign-ups opened ("09/22/2025"), or None."""
    m = re.fullmatch(r"(\d\d)/(\d\d)/(\d{4})", s.get("regStart") or "")
    return m and date(int(m[3]), int(m[1]), int(m[2]))


def rec1_items(catalog, entry, src, today, infos=None, whole=True):
    """`catalog`: [{section, group, description, sessions}] as read_rec1 gathers them. A program
    listed under several sections (Youth and Toddler) is one item, called youth only when every
    section listing it is Youth. `infos`: {session id: its details' info}, for the days a run leaves out; a run whose
    details couldn't be read is left out of this read, so its saved date stays, and is a problem line. The last item is
    THE CATALOG LINE (write_judged.py), when the list was read `whole`: every program still on it, so one that left it, as the City's do once their
    sign-ups are over, leaves the Town feed (BP app watch-every-place 49)."""
    seen, sections, infos = {}, {}, infos or {}
    for g in catalog:
        for s in g["sessions"]:
            seen.setdefault(s["id"], (g, s))
            sections.setdefault(s["id"], set()).add(g["section"].lower().startswith("youth"))
    out = []
    for sid, (g, s) in seen.items():
        if s.get("canceled"):
            continue
        f = {x["name"]: x["value"] for x in s.get("features") or []}
        off = rec1_off(infos[sid]) if infos.get(sid) else [] if sid not in infos else None
        if off is None:
            out.append({"problem": f"{s['text']} left out of this read: the days it skips couldn't be read, so its saved date stays"})
            continue
        day = rec1_next(f.get("dates"), f.get("days"), today, off or [], rec1_opened(s))
        if not day or not ahead(day, today):
            continue
        times = [rec1_clock(t) for t in (f.get("times") or "").split("-")]
        start = times[0] and datetime.combine(day, time(*times[0]), LOCAL)
        end = start and len(times) > 1 and times[1] and datetime.combine(day, time(*times[1]), LOCAL)
        place = f.get("location") or ""
        # The fee goes in its own field (inside-cards 14); the words keep how to sign up. Only a fee of 0 is Free: no
        # fee given is unknown, and stays null.
        price = s.get("price")
        cost = "Sign up on the City's registration site."
        # A group's text is about its one program; a group of several (Senior Citizen Activities) says nothing of each.
        about = said(plain(g.get("description"))) if len(g["sessions"]) == 1 else None
        out.append(judged(entry, src, title=rec1_title(s["text"], sections[sid] == {True}),
                          start=start.isoformat() if start else day.isoformat(), end=end.isoformat() if end else None,
                          all_day=not start, place="" if place.lower() in REC1_NO_PLACE else place,
                          blurb=" ".join(p for p in (about, cost) if p), price=None if price is None else f"${price:g}" if price else "Free",
                          closed=bool(s.get("sessionFull") or s.get("registrationOver")),
                          signup_by=rec1_signup_by(s, day), source_url=src["url"], source_uid=f"rec1:{sid}"))
    # A catalog that lists nothing is a bad read, not a City with no programs: it closes nothing.
    here = [f"rec1:{sid}" for sid, (_, s) in seen.items() if not s.get("canceled")]
    return out + ([{"kind": "catalog", "uid_prefix": "rec1:", "source_name": entry["_name"], "uids": here}] if here and whole else [])


def read_rec1(src, entry, today):
    """The catalog page carries a visitor key; its programs come from the same JSON calls the
    page makes: the tabs, the all-programs tab's groups, each group's sessions."""
    base = src["url"].rstrip("/")
    root = base.rsplit("/catalog", 1)[0]
    page = REC1_KEY.search(fetch(base)[1])
    if not page:
        raise RuntimeError("the catalog page no longer carries its page data")
    key = json.loads(html.unescape(page.group(1)))["checkoutData"]["key"]
    form = {"Content-Type": "application/x-www-form-urlencoded", "Accept": "application/json"}
    post = lambda path: json.loads(fetch(f"{root}/catalog/{path}", b"page=1", form)[1])
    tab = next(t["id"] for t in post(f"getTabs/{key}")["tabs"] if t["label"].lower().startswith("all"))
    catalog, listing = [], post(f"getItems/{key}/{tab}")
    whole = listing.get("hasMoreResults") is False  # only the first page is read: with more, the list isn't whole
    for section in listing["sections"]:
        for g in section["groups"]:
            if g.get("type") == "activity":
                got = post(f"getActivitySessions/{key}/{tab}/{g['id']}")
                whole = whole and len(got["items"]) == got.get("itemCount")
                catalog.append({"section": section["name"], "group": g["name"], "description": g.get("description"), "sessions": got["items"]})
    # The sessions call gives a run and its weekday, and leaves out the days the run skips: its details say them
    # ("No class on Nov 26"; BP app watch-every-place 47).
    infos = {}
    for s in (s for g in catalog for s in g["sessions"]):
        if s["id"] in infos or s.get("canceled") or "-" not in (rec1_dates(s)[0] or "") \
                or not rec1_next(*rec1_dates(s), today, opened=rec1_opened(s)):
            continue
        try:
            infos[s["id"]] = post(f"getSessionDetails/{key}/{s['id']}")["details"]["info"]
        except LeftForNextPart:
            raise
        except Exception:  # left out of this read, and the report says so
            infos[s["id"]] = None
    return rec1_items(catalog, entry, src, today, infos, whole)


# Town and junior teams (BP app school-search 12) ------------------------------------------

# Five town baseball teams post their seasons on HomeTeamsOnline as plain pages (robots.txt allows us; it bars agents
# named crawler, spider or parser, which BlockPartyBot isn't). A summer's page goes up in spring, so from October the
# next summer's is read. Every game in the next 90 days at a park within 20 miles comes in, home or away (the park's
# town is in its map link). A game two of ours play is on both teams' pages and is one Event, posted by the home team.
# Rows that aren't games ("Event Info": the Joes' fish fry and camps) and called-off rows stay out; a page read whole
# lets the writer call off a game gone from it (THE SCHEDULE LINE).
HTO_ROW = re.compile(r'<tr id="schedRow(\d+)" class="([^"]*)">(.*?)</tr>', re.S)
HTO_SKIP = {"type7", "type40"}  # called off; an Event, not a game
# A team's name that starts with its town: "Sartell Muskies" is the Muskies once the title says who plays.
TEAM_TOWNS = sorted(NEAR_TOWNS | {"Granite City"}, key=len, reverse=True)  # the St. Cloud area's old name


def nickname(name):
    """"Sartell Stone Poneys" is "Stone Poneys"; a team from a town past ours keeps its town ("Albertville Anglers")."""
    for t in TEAM_TOWNS:
        if name.startswith(t + " ") and len(name) > len(t) + 1:
            return name[len(t) + 1:]
    return name


def hto_season(today):
    return today.year + 1 if today.month >= 10 else today.year


def hto_cell(row, col):
    m = re.search(rf'class="schedCell [^"]*col_{col}"[^>]*>(.*?)</td>', row, re.S)
    return m.group(1) if m else ""


def cell_text(markup):
    return " ".join(html.unescape(re.sub(r"<[^>]+>", " ", markup)).split())


def hto_listings(page):
    """Every game row: its id, day, clock ("1:30 pm", "" when unset), opponent, whether it's away, park and town."""
    out = []
    for rid, cls, row in HTO_ROW.findall(page):
        day = re.search(r"schedRowDay_(\d{8})", cls)
        if not day or set(cls.split()) & HTO_SKIP or cell_text(hto_cell(row, "Details")) == "Event Info":
            continue
        opponent = cell_text(hto_cell(row, "Opponent"))
        clock = cell_text(hto_cell(row, "Time"))
        place = hto_cell(row, "Location")
        address = re.search(r"daddr=([^&\"']*)", place)
        parts = [p.strip() for p in unquote(html.unescape(address[1])).split(",")] if address else []
        out.append({"id": rid, "day": datetime.strptime(day[1], "%Y%m%d").date(),
                    "clock": clock if re.match(r"^\d{1,2}:\d{2} [ap]m$", clock) else "",
                    "opponent": opponent.removeprefix("@").strip(), "away": opponent.startswith("@"),
                    "park": cell_text(place), "town": parts[-2] if len(parts) >= 3 else ""})
    return out


def team_slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower().replace("'", "")).strip("-")


def team_game(entry, src, uid, start, all_day, home, away, place, town, sport):
    """One game of a town or junior team as the league's games come: titled "<home> <sport> vs <away>" by nickname,
    its About from the schedule alone,
    both teams' full names for the writer to find their teams."""
    teams = [nickname(home), nickname(away)]
    return {"kind": "event", "title": game_title(teams, sport), "start": start, "end": None, "all_day": all_day,
            "place": place, "town": town, "area": "game", "source_name": entry["_name"], "source_url": src["url"],
            "source_uid": uid, "trust": "official", "sure": True, "size": "everyday", "interest": "watch_sports",
            "blurb": game_about("", sport, teams[0], teams[1], many=True), "game": {"sport": sport, "teams": [home, away]}}


def hto_items(page, entry, src, today):
    me, items, met = src.get("team") or entry["_name"], [], Counter()
    listings = sorted(hto_listings(page), key=lambda l: (l["day"], l["clock"]))
    for l in listings:
        pair = "|".join(sorted(team_slug(t) for t in (me, l["opponent"])))
        met[(l["day"], pair)] += 1  # a doubleheader's second game is its own Event
        if not today <= l["day"] <= today + timedelta(DAYS_AHEAD) or l["town"] not in NEAR_TOWNS:
            continue
        home, away = (l["opponent"], me) if l["away"] else (me, l["opponent"])
        start = datetime.combine(l["day"], datetime.strptime(l["clock"], "%I:%M %p").time(), LOCAL).isoformat() \
            if l["clock"] else l["day"].isoformat()
        uid = f"hto:{l['day']}:{pair}:{met[(l['day'], pair)]}"
        items.append({**team_game(entry, src, uid, start, not l["clock"], home, away, l["park"], l["town"], "Baseball"),
                      "same": [uid], "home": not l["away"]})
    if listings:
        items.append({"kind": "schedule", "uid_prefix": "hto:", "from": today.isoformat(),
                      "through": (today + timedelta(DAYS_AHEAD)).isoformat(), "sources": [entry["_name"]]})
    return items


def read_hometeamsonline(src, entry, today):
    return hto_items(fetch(f"{src['url']}&p=schedule&viewseas=Summer_{hto_season(today)}&format=List")[1],
                     entry, src, today)


# The junior hockey teams' schedules come only from GameSheet, whose robots.txt bars AI bots by name, so it is never
# read (Jesse, 2026-11-21). Their ticket sites list the home games, which are the ones within 20 miles: the Norsemen's
# (Igniter, plain HTML) and the Lumberjacks' (Tix.com, the JSON its own page loads). A ticket list drops games once
# played or sold out, so it never writes a schedule line: a game it drops stays as it is.
IGNITER_GAME = re.compile(r'<p class="event-date">([^<]*)</p>\s*<p class="event-headline">([^<]*)</p>.*?'
                          r'href="/events/(\d+)-', re.S)


def season_day(month, day, today):
    """A day the page writes with no year: this year's, or next year's once this year's is two months gone."""
    for year in (today.year, today.year + 1):
        try:
            d = date(year, month, day)
        except ValueError:  # Feb 29 outside a leap year: it can only be next year's
            continue
        if d >= today - timedelta(60) or year > today.year:
            return d
    return None


def rival(headline, me):
    """The other team in "<visitor> vs <home>", when one of the two is ours."""
    teams = [t.strip() for t in html.unescape(headline).split(" vs ")]
    return next((t for t in teams if t != me), None) if len(teams) == 2 and me in teams else None


def igniter_items(page, entry, src, today):
    me, items = src.get("team") or entry["_name"], []
    for when, headline, eid in IGNITER_GAME.findall(page):
        m = re.match(r"^\w{3}, (\w{3}) (\d{1,2}), (\d{1,2}:\d{2} [ap]m)$", when.strip())
        other = rival(headline, me)
        if not m or not other:
            continue  # season tickets, a voucher
        day = season_day(datetime.strptime(m[1], "%b").month, int(m[2]), today)
        if not day or not today <= day <= today + timedelta(DAYS_AHEAD):
            continue
        start = datetime.combine(day, datetime.strptime(m[3], "%I:%M %p").time(), LOCAL).isoformat()
        items.append(team_game(entry, src, f"igniter:{eid}", start, False, me, other, src["venue"], src["town"], "Hockey"))
    return items


def read_igniter(src, entry, today):
    return igniter_items(fetch(src["url"], headers={"Accept": "text/html"})[1], entry, src, today)


def tix_price(e):
    """A Tix.com game's price from its list's lowest and highest: "$10", "From $1", "Free to $10", "Free" (BP app
    watch-every-place 51), None when the team hides its prices or gives none."""
    lo, hi = e.get("MinPrice"), e.get("MaxPrice")
    if e.get("SuppressPrices") or lo is None or hi is None or hi < lo:
        return None
    if lo == hi:
        return money(lo) if lo else "Free"
    # Jesse's "Tickets from $N" (watch-every-place 51); a free seat at the bottom says so.
    return f"Free to {money(hi)}" if not lo else f"From {money(lo)}"


def tix_items(data, entry, src, today):
    me, items = src.get("team") or entry["_name"], []
    for e in (e for group in data["payload"]["groupedEvents"] for e in group):
        other = rival(e.get("ProductionName") or "", me)
        if not other or not e.get("ActiveFlag", True):
            continue
        at = datetime.fromisoformat(e["EventDate"])
        if not today <= at.date() <= today + timedelta(DAYS_AHEAD):
            continue
        items.append(team_game(entry, src, f"tix:{e['EventId']}", at.replace(tzinfo=LOCAL).isoformat(), False, me,
                               other, e.get("VenueName") or src["venue"], src["town"], "Hockey"))
        if src.get("page"):  # the game's own ticket page, not the list's data (watch-every-place 51)
            items[-1]["source_url"] = f"{src['page'].rstrip('/')}/event/{e['EventId']}"
        if price := tix_price(e):
            items[-1]["price"] = price
    return items


def read_tix(src, entry, today):
    return tix_items(json.loads(fetch(src["url"])[1]), entry, src, today)


# The run ---------------------------------------------------------------------------------

READERS = {"ical": read_ical, "pathify": read_pathify, "cars511": read_roads,
           "finalsite-calendar": read_finalsite_calendar, "finalsite-news": read_finalsite_news,
           "csbsju-music": read_csbsju_music,
           "abbey": read_abbey,
           "civicplus-hcms": read_hcms, "rec1": read_rec1, "mshsl": read_league, "gobound": read_bound,
           "diocese": read_diocese, "hometeamsonline": read_hometeamsonline, "igniter": read_igniter,
           "tix": read_tix, "sidearm": read_sidearm}


# The readers of one school's, college's or club's own teams: whose games are ours().
TEAM_READERS = {"mshsl", "gobound", "hometeamsonline", "igniter", "tix", "sidearm"}


def reader_of(src):
    """The reader a source names, or ical for an iCal feed, which names none."""
    return src.get("reader") or ("ical" if src.get("kind") == "ical" else None)


def source_key(entry, src):
    return f"{entry['_name']}|{src['url']}"


def still_ahead(items, today):
    """A copy's items less the days gone by."""
    return [i for i in items if not i.get("start") or (i.get("end") or i["start"])[:10] >= today.isoformat()]


FIRECRAWL_DAYS = (0, 3)  # Monday and Thursday: the three calendars cost 7 credits a read (watch-every-place 70)
FIRECRAWL_KEPT = 3       # days a copy serves between them; an older one (a read that failed) is read again any day


def from_firecrawl(src, entry, today, db=None, scrape=firecrawl):
    """A Finalsite calendar that refuses the cloud's own fetch (`read_from: firecrawl`; the school allows our reading,
    Jesse, 2026-12-25), read through Firecrawl on FIRECRAWL_DAYS and kept in Storage for the days between."""
    if not db and not key_headers():
        raise RuntimeError("read through Firecrawl: its copy needs the database's key")
    db, path = db or Db(), f"place-sources/firecrawl-reads/{entry['id']}-{reader_of(src)}.json"
    try:
        kept = json.loads(db.storage_get(path))
    except DbError as ex:
        if "not_found" not in str(ex) and "not found" not in str(ex).lower():
            raise
        kept = None  # its first read
    age = (today - date.fromisoformat(kept["day"])).days if kept else None
    if kept and (age <= 0 or age <= FIRECRAWL_KEPT and today.weekday() not in FIRECRAWL_DAYS):
        return still_ahead(kept["items"], today)
    items = read_finalsite_calendar(src, entry, today, lambda url, **_: (200, scrape(url, "rawHtml", plain=True)))
    db.storage_overwrite(path, json.dumps({"day": today.isoformat(), "items": items}).encode(), "application/json")
    return items


def read_all(entries, today, readers=READERS, saved=None, stop=None):
    """Every reader source of these entries. One that fails is named in the summary and
    never stops the others. The schools' listings become games once every school is read,
    since both teams list the same game; on a morning every school was read, a schedule
    line tells the writer the list is whole, so a game missing from it was called off. A school
    whose schedule showed 0 games is left off the line: its games stay as they are.

    In a timed part, `saved` holds what each source gave in the morning's earlier parts, which
    is not read again (this part's are added to it), and no source starts after `stop`."""
    global PART_STOP
    items, summary, listings = [], [], []
    saved, PART_STOP = ({} if saved is None else saved), stop
    for e in entries:
        for s in e.get("sources") or []:
            name = reader_of(s)
            if not name:
                continue
            key = source_key(e, s)
            if key not in saved:
                if late(stop):
                    continue  # left for the next part
                try:
                    read = from_firecrawl if s.get("read_from") == "firecrawl" else readers[name]
                    saved[key] = [read(s, e, today), None]
                except LeftForNextPart:
                    continue  # its calls ran past the part: read whole next part
                except Exception as ex:  # a site down or changed is a line in the summary
                    saved[key] = [[], f"{type(ex).__name__}: {ex}"[:300]]
            got, error = saved[key]
            # A reader's own trouble with one listing is a line in the report; the rest of what it read stands.
            error = error or "; ".join(g["problem"] for g in got if "problem" in g) or None
            got = [g for g in got if "problem" not in g]
            row = {"source": e["_name"], "entry_id": e.get("id"), "reader": name, "url": s["url"], "items": len(got),
                   "error": error}
            # A listing's day comes back from a part's file as text.
            listings += [{**g["listing"], "day": date.fromisoformat(str(g["listing"]["day"]))} for g in got if "listing" in g]
            items += [dict(g) for g in got if "listing" not in g]  # one_each changes them; the part's file keeps them whole
            if not got and not error and name in ("mshsl", "gobound"):
                row["note"] = "0 games on its schedule: its games are left as they are"
            summary.append(row)
    items = one_each(items)
    # A game in a lent gym is on the lender's calendar alone, under a school that plays (bound_items): with one calendar
    # not read, a game missing from the others was not called off (BP app watch-every-place 83).
    if any(r["error"] for r in summary if r["reader"] == "gobound"):
        items = [i for i in items if not (i["kind"] == "schedule" and i["uid_prefix"] == "bound:")]
    schools = [r for r in summary if r["reader"] == "mshsl"]
    if schools:
        found, left = games(listings, today)
        items += found
        read = sorted(r["source"] for r in schools if r["items"])
        if read and not any(r["error"] for r in schools):
            items.append({"kind": "schedule", "uid_prefix": "mshsl:", "from": today.isoformat(),
                          "through": (today + timedelta(GAME_DAYS)).isoformat(), "sources": read})
        summary.append({"source": "High school games", "reader": "games", "url": LEAGUE, "items": len(found),
                        "error": None, "note": f"{left['outside']} listings outside 20 miles, {left['waiting']} "
                        f"waiting for an opponent, {left['lower']} lower levels; venues outside or not yet measured: "
                        + (", ".join(sorted(left["unplaced"])) or "none")})
    return items, summary


TODAY = date(2026, 10, 14)
CITY = {"_name": "City of St. Joseph", "_town": "st-joseph-mn"}


def sample(name):
    return (SAMPLES / name).read_text()


def t_robots():
    from run import parse_robots, allowed
    kennedy = parse_robots("User-agent: sitebot\nDisallow: /\n\nUser-agent: *\nCrawl-delay: 5\nDisallow: /fs/\n"
                           "Allow: /fs/login$\n\n# Page Exclusions\nUser-agent: *\n"
                           "Disallow: /kennedy-news/kennedy-news-stories/~\n")
    assert allowed(kennedy, "/calendar?cal_date=2026-11-01") and allowed(kennedy, "/kennedy-news")
    assert not allowed(kennedy, "/kennedy-news/kennedy-news-stories/~board/x"), "the second * group counts too"
    assert not allowed(kennedy, "/fs/calendar-manager/events.ics?feed_id=1")
    assert allowed(kennedy, "/fs/login") and not allowed(kennedy, "/fs/login/x"), "$ ends the path"
    longest = parse_robots("User-agent: *\nDisallow: /a\nAllow: /a/b\nDisallow: /*.ics\n")
    assert allowed(longest, "/a/b/c") and not allowed(longest, "/a/x") and not allowed(longest, "/cal/x.ics")
    assert parse_robots("User-agent: BlockPartyBot\nDisallow: /a\n\nUser-agent: *\nDisallow: /\n") == [(False, "/a")]
    assert allowed(parse_robots("<!doctype html><html>a portal page</html>"), "/api/x"), "no rules: allowed"
    import run
    run._robots["https://down.example"], run._unreadable["https://down.example"] = run.STAY_OUT, "[Errno 104] reset"
    run._robots["https://no.example"] = run.STAY_OUT
    for url, said in (("https://down.example/x", "could not be read"), ("https://no.example/x", "disallows")):
        try:
            run.fetch(url)
            raise AssertionError(f"{url} was fetched")
        except RuntimeError as e:
            assert said in str(e), (url, str(e))


def t_closings_wait():
    """A calendar's closing goes up a week before its day (BP app town-feed 50). Titles from the live calendars."""
    days = lambda occur: finalsite_calendar_items(
        f'<a class="x" title="No School - Winter Break" data-occur-id="{occur}" href="#"></a>',
        "https://k/calendar", CITY, {"url": "https://k/calendar"}, date(2026, 11, 6))[0]
    winter = days("774605_2026-12-21T00:00:00Z_2027-01-02T00:00:00Z")
    assert (winter["start"], winter["end"], winter["shows_from"], winter["blurb"]) == (
        "2026-12-21", "2027-01-01", "2026-12-14", "Dec 21 to Jan 1"), winter
    workshop = days("774603_2026-11-25T00:00:00Z_2026-11-26T00:00:00Z")
    assert (workshop["end"], workshop["blurb"]) == (None, "Wednesday, Nov 25"), workshop
    src, say = {"url": "https://x.org"}, lambda title, **more: judged(CITY, src, kind="news", title=title, **more)
    for title in ("Holiday - City Offices Closed", "Alcuin and Clemens Library Closed", "No School - Winter Break",
                  "No Classes", "Late Start", "Two-hour Early Dismissal", "Early Release"):
        assert NEWS.search(title) and say(title, start="2026-12-21")["shows_from"] == "2026-12-14", title
    title = "Columbus Day Holiday"
    assert is_news(title, True) and "shows_from" not in say(title, start="2026-10-12"), title
    for title in ("Holiday Sales at the Art and Heritage Place", "Holiday Sale at Art and Heritage", "Holiday Craft & Bake Sale",
                  "Holiday Market", "Alumni Holiday Party"):
        assert not is_news(title, True) and not is_news(title, False), title
    for title in ("Holiday - City Offices Closed", "Holiday Hours at the Library", "Holiday Break"):
        assert is_news(title, True) and is_news(title, False), title
    # A clock on it is somewhere to go (BP app watch-every-place 44): two of the campus library's, and a radio station's evening.
    for title in ("Holiday Door Hangers for your Dorm!", "Holiday Crafts!", "Holiday Hope Event"):
        assert not is_news(title, False), title
    hope = diocese_items("BEGIN:VEVENT\r\nUID:1-hope\r\nSUMMARY:Holiday Hope Event — St. Cloud\\, Calvary Community Church\r\n"
                         "DTSTART;TZID=America/Chicago:20261208T180000\r\nDTEND;TZID=America/Chicago:20261208T200000\r\n"
                         "DESCRIPTION:That’s why Spirit 92.9 is hosting an event designed to offer you hope.\r\n"
                         "LOCATION:Calvary Community Church\\, 1200 Roosevelt Rd\\, St. Cloud\\, MN\r\nGEO:45.54;-94.16\r\n"
                         "URL:https://thecentralminnesotacatholic.org/event/holiday-hope-event-st-cloud-calvary-community-church/\r\n"
                         "END:VEVENT\r\n", CITY, {"url": "https://thecentralminnesotacatholic.org/?ical=1"}, date(2026, 11, 23))[0]
    assert (hope["kind"], hope["title"], hope["start"], hope["end"]) == (
        "event", "Holiday Hope Event", "2026-12-08T18:00:00-06:00", "2026-12-08T20:00:00-06:00"), hope
    assert hope["source_name"] == "Spirit 92.9", hope["source_name"]  # its host, not the church it rents (53)
    assert say("Winter Break", start="2026-12-21").get("shows_from") is None, "the words have to say so"
    assert "shows_from" not in say("City Offices Closed"), "no day to wait for"
    assert "shows_from" not in say("Highway 23 closure", start="2026-12-21", category="road"), "a road report goes up"
    assert not NEWS.search("Closed Captioned Film") and "shows_from" not in judged(CITY, src, title="Closed", start="2026-12-21")
    timed = say("Late Start", start="2026-12-21T10:00:00-06:00", end="2026-12-21T15:00:00-06:00")
    assert (timed["shows_from"], timed["blurb"]) == ("2026-12-14", "Monday, Dec 21"), timed
    run = say("Library Closed", start="2026-11-25", end="2026-11-28")
    assert run["blurb"] == "Nov 25 to Nov 28", run
    assert say("Library Closed", start="2026-11-25", blurb="Back Sunday at 6pm.")["blurb"] == "Back Sunday at 6pm."


def t_ical():
    ics = ("BEGIN:VEVENT\r\nUID:7\r\nSUMMARY:Fare for All\r\nDTSTART:20261207T153000\r\n"
           "DTEND:20261207T173000\r\nLOCATION: - 610 County Rd 2  St. Joseph MN \r\n 56374\r\n"
           "DESCRIPTION:<p>Groceries\\, cheap</p>\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nUID:8\r\nSUMMARY:Holiday - City Offices Closed\r\nDTSTART;VALUE=DATE:20261126\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nUID:9\r\nSUMMARY:Film\r\nDTSTART:20261204T190000\r\n"
           "LOCATION:Saint John's University - 2850 Abbey Plaza St. Joseph MN 56374\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nUID:10\r\nSUMMARY:Old meeting\r\nDTSTART:20261005T180000\r\nEND:VEVENT\r\n")
    src = {"url": "https://www.stjosephmn.gov/common/modules/iCalendar/iCalendar.aspx?catID=25&feed=calendar"}
    fare, closed, film = ical_items(ics, CITY, src, date(2026, 10, 6))
    assert (fare["start"], fare["end"]) == ("2026-12-07T15:30:00-06:00", "2026-12-07T17:30:00-06:00"), fare
    assert fare["place"] == "610 County Rd 2 St. Joseph MN 56374" and fare["blurb"] == "Groceries, cheap"
    assert fare["source_url"] == "https://www.stjosephmn.gov/Calendar.aspx?EID=7" and fare["source_uid"] == "7"
    linked = ical_items("BEGIN:VEVENT\r\nUID:11\r\nSUMMARY:Council\r\nDTSTART:20261207T180000\r\n"
                        "DESCRIPTION:https://www.stjosephmn.gov/calendar.aspx?EID=2354\r\nEND:VEVENT\r\n",
                        CITY, src, date(2026, 10, 6))[0]
    assert linked["blurb"] is None, "a description that is only a link is none"
    assert said("See https://x.org for more") == "See https://x.org for more"
    assert (closed["kind"], closed["start"], closed["all_day"]) == ("news", "2026-11-26", True), closed
    assert (closed["shows_from"], closed["blurb"]) == ("2026-11-19", "Thursday, Nov 26"), "a closing waits and says its day"
    assert "shows_from" not in fare, "an Event doesn't wait this way"
    assert film["place"].startswith("Saint John's University"), "a St. Joseph source's event is kept wherever it is"
    assert clock(datetime(2026, 1, 1, 18, 0)) == "6 PM"
    sals = ical_items("BEGIN:VEVENT\r\nUID:12\r\nSUMMARY:Bingo Night\r\nDTSTART;TZID=UTC:20261020T183000\r\n"
                      "DTEND;TZID=UTC:20261020T200000\r\nEND:VEVENT\r\n"
                      "BEGIN:VEVENT\r\nUID:13\r\nSUMMARY:Fair week\r\nDTSTART;VALUE=DATE:20261109\r\n"
                      "DTEND;VALUE=DATE:20261115\r\nEND:VEVENT\r\n", CITY, src, date(2026, 10, 6))
    assert (sals[0]["start"], sals[0]["end"]) == ("2026-10-20T18:30:00-05:00", "2026-10-20T20:00:00-05:00"), \
        "a feed's TZID=UTC is the town's clock (Sal's page says 6:30 pm)"
    assert (sals[1]["start"], sals[1]["end"]) == ("2026-11-09", "2026-11-14"), "an all-day run keeps its last day"
    assert when((";VALUE=DATE", "20261126"))[1] and when(("", "20261020T233000Z"))[0].hour == 18


def t_diocese():
    """The diocesan paper's feed as read 2026-11-13 (15 of its 30, contacts blanked): Events within 20 miles of St.
    Joseph, by their map point, else by the town their address names; online and far ones out (BP app
    nothing-scheduled 02)."""
    paper, src = {"_name": "The Central Minnesota Catholic events"}, {"url": "https://x.org/events/?ical=1", "trust": "squishy"}
    ics, day = sample("diocese-calendar.ics"), date(2026, 11, 13)
    got = diocese_items(ics, paper, src, day)
    assert [(i["start"][:10], i["title"], i["source_name"], i["town"]) for i in got] == [
        ("2026-11-13", "Toys for Tots Collection", "Catholic Charities", "St. Cloud"),  # no map point: its address, St Cloud
        ("2026-11-17", "Our Sacred Universe Story", "Franciscan Sisters of Little Falls", "St. Cloud"),  # "— Little Falls"
        ("2026-11-22", "Holy Spirit Bouja", "Holy Spirit Church", "St. Cloud"),
        ("2026-11-22", "Breakfast", "St. Anne’s Christian Women of Luxemburg", "Luxemburg"),  # mail goes to St. Cloud
        ("2026-11-27", "Divine Mercy Chaplet", "Poor Clares of Sauk Rapids", "Sauk Rapids"),
        ("2026-12-06", "Breakfast", "Knights of Columbus", "St. Joseph"),
        ("2026-12-06", "Christmas Concert", "Church of St. Boniface", "Cold Spring")], \
        "Box of Joy (no town), Taizé and Lessons and Carols (Little Falls, 28 miles) and the virtual one stay out"
    toys, bouja = got[0], got[2]
    assert (toys["start"], toys["end"], toys["all_day"]) == ("2026-11-13T09:00:00-06:00", "2026-12-04", False), \
        "a drop-off open all day on many days is one Event to its last day"
    run = "run:https://thecentralminnesotacatholic.org/event/toys-for-tots-collection-st-cloud-catholic-charities/"
    assert toys["source_uid"] == run and toys["source_url"].endswith("/2026-11-13/"), toys
    tomorrow = diocese_items(ics, paper, src, date(2026, 11, 14))[0]
    assert (tomorrow["start"][:10], tomorrow["source_uid"]) == ("2026-11-16", run), "the same Event at its next day"
    last = diocese_items(ics, paper, src, date(2026, 12, 4))[0]
    assert (last["start"], last["end"], last["source_uid"]) == ("2026-12-04T09:00:00-06:00", "2026-12-04T16:00:00-06:00",
                                                                run), f"its last day alone is still the run's Event: {last}"
    from write_judged import plan, interest_ids
    row = plan([tomorrow], [], date(2026, 11, 14), interest_ids())["events"][0]["row"]
    stored = {**{k: row[k] for k in ("title", "event_date", "start_time", "all_day", "location", "source_name",
                                     "source_uid", "category")},
              "id": "e1", "status": "approved", "shows_from": None, "review_reason": None, "cancelled_at": None,
              "found": True, "mentions": [{"source_name": row["source_name"], "source_uid": run, "source_url": "u",
                                           "trust": "squishy", "sure": True}]}
    again = plan([last], [stored], date(2026, 12, 4), interest_ids())
    assert [g["id"] for g in again["events"]] == ["e1"] and again["outcomes"][0][0] == "merged", again["outcomes"]
    oneoff = ics.replace("toys-for-tots-collection-st-cloud-catholic-charities/2026-12-04/",
                         "toys-for-tots-collection-st-cloud-catholic-charities/")
    assert diocese_items(oneoff, paper, src, date(2026, 12, 4))[0]["source_uid"].startswith("100"), \
        "a long day that is no series' sitting (the monastery's retreat) keeps its own id, so it can merge"
    assert bouja["source_uid"] == "10009179-1795336200-1795345200@thecentralminnesotacatholic.org", \
        "a morning's fundraiser on two Sundays is one card, at its next"
    assert [i["place"] for i in got] == [
        "Catholic Charities – Emergency Services", "Franciscan Welcoming House", "Bouja Shack – St. Elizabeth Ann Seton School",
        "St. Wendelin Parish", "St. Clare Monastery", "St. Joseph Parish", "St. Boniface Parish"], \
        "the venue alone, its town on its own: the writer's place line is 'St. Wendelin Parish, Luxemburg'"
    assert "Knights of Columbus hosts" in got[5]["blurb"]
    assert (got[5]["trust"], got[5]["area"], got[5]["interest"]) == ("squishy", "announced", None)
    # Taizé's address with no map point names Little Falls; a far parish named for St. Joseph names Grey Eagle; the
    # virtual pause set at the monastery is still online.
    taize = "LOCATION:St. Francis Convent – Little Falls\\, 116 8th Ave SE"
    far = (ics.replace("GEO:45.9658516;-94.3627766\n", "")
           .replace("SUMMARY:Advent Lessons", "SUMMARY:Advent Vespers").replace(
               "LOCATION:Little Falls – Our Lady of Lourdes\\, 208 W. Broadway\\, Little Falls",
               "LOCATION:Church of St. Joseph\\, 1 Main St\\, Grey Eagle").replace("GEO:45.9777003;-94.3722855\n", "")
           .replace("LOCATION:MN\nCATEGORIES:Advent", "LOCATION:St. Benedict’s Monastery – St. Joseph\\, 104 Chapel Ln\\, "
                    "St. Joseph\\, MN\\, 56374\nGEO:45.5630238;-94.3195957\nCATEGORIES:Advent"))
    assert taize in far and "Grey Eagle" in far and far.count("GEO:45.5630238") == 1, "the fixture changed"
    assert [i["title"] for i in diocese_items(far, paper, src, day)] == [i["title"] for i in got], \
        "far ones stay out: Taizé with no map point, a St. Joseph-named parish in Grey Eagle, the virtual pause"
    # No map point: the town its address names decides alone. Taizé's convent in Little Falls (28 miles) is out; the
    # same sitting at a St. Cloud address is in.
    assert "GEO:45.9658516" not in far and "Taizé Prayer" not in {i["title"] for i in diocese_items(
        far, paper, src, day)}, "no map point and an address in a far town: out"
    in_town = far.replace("116 8th Ave SE\\, Little Falls\\, MN", "116 8th Ave SE\\, St. Cloud\\, MN")
    assert "Taizé Prayer" in {i["title"] for i in diocese_items(in_town, paper, src, day)}, \
        "no map point and an address in a nearby town: in"


def t_diocese_repeats():
    """What the paper repeats from a host Block Party reads stays that host's Event: the monastery's retreat, the City's
    Fare for All (live rows of 2026-11-13; the paper lists Fare for All at Resurrection Lutheran, 610 Co. Rd. 2)."""
    from write_judged import plan, interest_ids
    ev = lambda summary, start, end, place, url, geo="": (
        f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:{start}\r\nDTEND;TZID=America/Chicago:{end}\r\nUID:{url}@x\r\n"
        f"SUMMARY:{summary}\r\nURL:https://thecentralminnesotacatholic.org/event/{url}/\r\nLOCATION:{place}\r\n{geo}END:VEVENT\r\n")
    ics = (ev("Grounding Our Emotions During Tough Times — St. Joseph\\, Spirituality Center", "20261117T090000",
              "20261117T113000", "St. Benedict’s Monastery – St. Joseph\\, 104 Chapel Ln\\, St. Joseph\\, MN\\, 56374",
              "grounding/2026-11-17", "GEO:45.5630238;-94.3195957\r\n")
           + ev("Fare for All — St. Joseph\\, Resurrection Lutheran Church", "20261207T153000", "20261207T173000",
                "Resurrection Lutheran Church\\, 610 Co. Rd. 2\\, St. Joseph\\, MN\\, 56374", "fare-for-all/2026-12-07"))
    listed = lambda title, day, at, place, host, uid, category: {
        "id": uid, "status": "approved", "title": title, "event_date": day, "start_time": at, "all_day": False,
        "location": place, "source_name": host, "source_uid": uid, "category": category, "shows_from": None,
        "review_reason": None, "cancelled_at": None, "found": True,
        "mentions": [{"source_name": host, "source_uid": uid, "source_url": "u", "trust": "official", "sure": True}]}
    have = [listed("Grounding Emotions in Tough Times", "2026-11-17", "9 AM", None, "Sisters of the Order of Saint Benedict",
                   "10000617-1794906000-1794913200@sbm.osb.org", "talks"),
            listed("Fare for All", "2026-12-07", "3:30 PM", "610 County Rd 2", "City of St. Joseph", "2336", "markets")]
    items = diocese_items(ics, {"_name": "The Central Minnesota Catholic events"}, {"url": "u", "trust": "squishy"},
                          date(2026, 11, 13))
    r = plan(items, have, date(2026, 11, 13), interest_ids())
    assert [o[0] for o in r["outcomes"]] == ["merged", "merged"], r["outcomes"]


def t_pathify():
    src = {"url": "https://my.csbsju.edu/api/v2/events/unauthenticated/?calendar=2,165,166,193,212,224"}
    got = pathify_items(json.loads(sample("csbsju-events.json")), {"_name": "CSB SJU events"}, src, TODAY)
    titles = [i["title"] for i in got]
    assert len(got) == 10 and titles.count("Free Art Prints from The Saint John's Bible") == 1, titles
    assert not any(w in t for t in titles for w in ("Barre", "Oja", "Dance Team", "Admission", "Exploration Fair")), \
        "classes, away games, halftime shows, visit days, career fairs"
    salvage = next(i for i in got if i["title"] == "Salvage")
    assert salvage["start"] == "2026-10-14T14:00:00-05:00" and salvage["town"] == "Collegeville" and salvage["interest"] is None
    rinks = pathify_items([
        {"id": 7, "title": "Saint John's University Hockey vs UW-Superior (Senior Night)", "location": "Herb Brooks National Hockey Center",
         "calendar": {"name": "SJU Athletics"}, "start_date": "2026-11-07T01:00:00Z", "all_day": False},
        {"id": 8, "title": "College of Saint Benedict Hockey vs Lake Forest", "location": "St. Cloud, Minn., Ritsche Arena",
         "calendar": {"name": "CSB Athletics"}, "start_date": "2026-11-07T01:00:00Z", "all_day": False},
        {"id": 9, "title": "Saint John's University Hockey at UW-Eau Claire", "location": "Hobbs Ice Arena - Eau Claire, Wis.",
         "calendar": {"name": "SJU Athletics"}, "start_date": "2026-11-08T01:00:00Z", "all_day": False}], {"_name": "x"}, src, TODAY)
    assert [(i["title"], i["place"], i["town"], i["start"]) for i in rinks] == [
        ("SJU Hockey vs UW-Superior: Senior Night", "St. Cloud, Minn., Herb Brooks National Hockey Center", "St. Cloud", "2026-11-06T19:00:00-06:00"),
        ("CSB Hockey vs Lake Forest", "St. Cloud, Minn., Ritsche Arena", "St. Cloud", "2026-11-06T19:00:00-06:00")], \
        "hockey's two home rinks count as home, an away rink doesn't"
    football = next(i for i in got if "Football" in i["title"])
    assert (football["town"], football["interest"], football["source_name"]) == ("Collegeville", "watch_sports", "SJU Athletics")
    homecoming = next(i for i in got if i["title"] == "Homecoming 2026")
    assert (homecoming["start"], homecoming["all_day"], homecoming["end"]) == ("2026-10-17", True, None), homecoming
    closed = next(i for i in got if "Closed" in i["title"])
    assert (closed["kind"], closed["category"], closed["start"]) == ("news", "campus", "2026-11-25"), closed
    sale = next(i for i in got if "Craft Sale" in i["title"])
    assert (sale["town"], sale["interest"], sale["source_name"]) == ("St. Cloud", "faith", "Saint Benedict's Monastery")
    home = pathify_items([{"id": 1, "title": "Rainbow Support Evening", "location": "104 Chapel Lane, Saint Joseph, MN, USA",
                           "calendar": {"name": "St. Benedict's Monastery"}, "start_date": "2026-11-13T01:00:00Z",
                           "all_day": False}], {"_name": "x"}, src, TODAY)[0]
    assert (home["place"], home["town"]) == ("Saint Benedict's Monastery", "St. Joseph"), home
    assert next(i for i in got if "Fix-It" in i["title"])["interest"] == "books"
    assert got[0]["source_url"].startswith("https://my.csbsju.edu/public/events/") and got[0]["area"] == "campus"
    mass, week = pathify_items([
        {"id": 2, "title": "9 p.m. Student Mass", "location": "Saint John's Abbey and University Church",
         "calendar": {"name": "Campus Events"}, "start_date": "2026-10-25T14:00:00Z", "end_date": "2026-10-25T15:00:00Z",
         "all_day": False},
        {"id": 3, "title": "Festival of Cultures", "location": "", "calendar": {"name": "Campus Events"},
         "start_date": "2026-11-09T06:00:00Z", "start_day": "2026-11-09", "end_date": "2026-11-14T23:59:59.999999Z",
         "all_day": True}], {"_name": "x"}, src, TODAY)
    assert (mass["start"], mass["end"]) == ("2026-10-25T21:00:00-05:00", "2026-10-25T22:00:00-05:00"), mass
    assert (week["start"], week["end"]) == ("2026-11-09", "2026-11-14"), week
    assert title_clock("Unplugged at 7", datetime(2026, 1, 1, 9), None) == (datetime(2026, 1, 1, 9), None)
    # Its calendar row as read on Nov 18 (the About is the live Event's, smooth-mornings 17).
    unplugged = pathify_items([
        {"id": 5006397, "title": "Unplugged at Alcuin: June Kapinos", "location": "Learning Commons",
         "calendar": {"name": "Library"}, "start_date": "2026-11-18T13:00:00Z", "end_date": "2026-11-18T14:00:00Z",
         "all_day": False, "ticket_url": "",
         "description": "<p>Join June Kapainos for Unplugged at Alcuin! A music student at The College of Saint Benedict "
                        "and a lifelong musician, she plays and writes music of many different genres.</p>"
                        "<p>The Schu, Fireplace Lounge, Learning Commons</p><p>7-8pm</p>"}], {"_name": "x"}, src, TODAY)[0]
    assert (unplugged["start"], unplugged["end"]) == ("2026-11-18T19:00:00-06:00", "2026-11-18T20:00:00-06:00"), \
        "a calendar's clock 12 hours off its own About's takes the About's"
    from write_judged import plan, interest_ids
    row = plan([unplugged], [], TODAY, interest_ids())["events"][0]["row"]
    assert (row["event_date"], row["start_time"], row["end_at"]) == ("2026-11-18", "7 PM", "2026-11-18T20:00:00-06:00"), row
    at = lambda start, blurb, end=None: (lambda i: (i["start"], i.get("end")))(
        judged({"_name": "x"}, {}, title="x", start=start, blurb=blurb, **({"end": end} if end else {})))
    assert at("2026-11-18T11:00:00-06:00", "Soup and bread, 11-1pm") == ("2026-11-18T11:00:00-06:00", None), \
        "a range across noon starts in the morning"
    assert at("2026-11-21T07:00:00-06:00", "Serving 7-10am. Tickets until 7pm Friday.")[0] == "2026-11-21T07:00:00-06:00", \
        "an About that also gives the calendar's clock leaves it be"
    assert at("2026-11-21T21:00:00-06:00", "Pancakes at 9am", "2026-11-21T23:00:00-06:00") == (
        "2026-11-21T09:00:00-06:00", "2026-11-21T11:00:00-06:00"), "back 12 hours too"
    assert at("2026-11-21T07:00:00", "At 7 p.m.") == ("2026-11-21T19:00:00", None), "a clock with no zone keeps none"
    assert at("2026-11-21T07:30:00-06:00", "7-8pm")[0] == "2026-11-21T07:30:00-06:00", "only exactly 12 hours"
    url = pathify_url(src["url"], TODAY)
    assert "calendar=2,165,166,193,212,224&in_range_after=2026-10-14T05:00:00Z&in_range_before=2027-01-12T06:00:00Z" in url, url
    assert "&field=description&" in url and "&field=ticket_url&" in url, url
    show = lambda i, day, hours, rule="FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR,SA": {
        "id": i, "title": "Reflection: Selected Works", "location": "Benedicta Arts Center", "calendar": {"name": "Campus Events"},
        "start_date": f"{day}T16:00:00Z", "end_date": (datetime.fromisoformat(f"{day}T16:00:00+00:00") + timedelta(hours=hours)).isoformat(),
        "all_day": False, "recurrence_rule": rule}
    shown = pathify_items([show(10, "2026-11-11", 11), show(11, "2026-11-12", 11), show(12, "2026-12-14", 11),
                           dict(show(13, "2026-11-20", 2), recurrence_rule=None)], {"_name": "x"}, src, date(2026, 11, 11))
    assert [(i["start"][:10], i["end"], i["source_uid"]) for i in shown] == [
        ("2026-11-11", "2026-12-14", "run:Reflection: Selected Works"), ("2026-11-20", "2026-11-20T12:00:00-06:00", "13")], \
        "a show open for days is one Event to its last day; a one-off of its name is its own"
    play = pathify_items([dict(show(20, "2026-11-12", 2.5, "FREQ=WEEKLY;BYDAY=TH,FR,SA"), title="The Crucible"),
                          dict(show(21, "2026-11-13", 2.5, "FREQ=WEEKLY;BYDAY=TH,FR,SA"), title="The Crucible")],
                         {"_name": "x"}, src, date(2026, 11, 11))
    assert [i["source_uid"] for i in play] == ["20"], "a play's nights stay one card a night, at its next"
    retreat, talk = pathify_items([
        {"id": 4155871, "title": "Grounding Our Emotions", "location": "104 Chapel Lane, Saint Joseph, MN, USA",
         "calendar": {"name": "St. Benedict's Monastery"}, "start_date": "2026-11-03T15:00:00Z", "all_day": False,
         "ticket_url": "https://sbm.osb.org/event/grounding-our-emotions-during-tough-times/2026-11-03/"},
        {"id": 5, "title": "Salvage", "location": "Clemens Library", "calendar": {"name": "Library"},
         "start_date": "2026-11-03T20:00:00Z", "all_day": False, "ticket_url": ""}], {"_name": "x"}, src, TODAY)
    circle = pathify_items([{"id": 6, "title": "Contemplative Drumming Circle", "calendar": {"name": "Spiritual Life"},
                             "location": "14215 Fruit Farm Road, Collegeville, MN, USA", "all_day": False,
                             "start_date": "2026-12-01T23:30:00Z", "ticket_url": ""}], {"_name": "x"}, src, TODAY)[0]
    assert circle["place"] == "Episcopal House of Prayer, Collegeville", circle["place"]
    assert (retreat["source_url"], retreat["source_uid"]) == (
        "https://sbm.osb.org/event/grounding-our-emotions-during-tough-times/2026-11-03/", "4155871"), \
        "an Event with a sign-up page links to it, still known by the calendar's id"
    assert talk["source_url"] == "https://my.csbsju.edu/public/events/5", "no sign-up page: the calendar's own page"
    assert campus_blurb("<p>SJU Football vs Gustavus</p><p>Tickets: https://tickets.csbsju.edu/x</p>",
                        "SJU Athletics") is None, "a game shows no About"
    assert campus_blurb("", "Library") is None and campus_blurb(None, "Library") is None
    assert campus_blurb("<p class='a'><span>Join Purl &amp; Looped&mdash;the chillest knitting club!</span></p>\n"
                        "<p>&nbsp;</p><p>Monday, 4pm<br/>All are Welcome!</p>", "Library") \
        == "Join Purl & Looped—the chillest knitting club!\nMonday, 4pm\nAll are Welcome!", \
        "the organizer's words as plain text, a line to each paragraph"
    lead = '<p><a href="https://www.csbsju.edu/sot/theology-day/"><strong>Theology Day</strong></a></p>\n<p>&nbsp;</p>\n'
    ai, enemy, webinar = pathify_items([  # the School of Theology's calendar, 2026-12-31 (BP app town data loop, ledger 944)
        {"id": 5007484, "title": "What does it mean to \u201clove our enemies\u201d\u2014and how can such a command take root "
         "in our lives today?\u2026", "description": lead + "<p><strong>And Who is My Enemy?</strong></p>\n<p>What does it "
         "mean to &ldquo;love our enemies&rdquo;</p>", "location": "Emmaus Hall, St John's Rd, Collegeville, MN, USA",
         "calendar": {"name": "School of Theology"}, "start_date": "2027-01-29T15:00:00Z", "all_day": False},
        {"id": 5007485, "title": "Magnifica Humanitas: Human Dignity in the Age of AI", "description": lead +
         "<p><strong>Magnifica Humanitas: Human Dignity in the Age of AI</strong></p>", "location": "Emmaus Hall",
         "calendar": {"name": "School of Theology"}, "start_date": "2027-01-15T15:00:00Z", "all_day": False},
        {"id": 7, "title": "Learn about our programs...", "description": "<p>Join us online.</p>", "location": "Zoom",
         "calendar": {"name": "School of Theology"}, "start_date": "2027-02-17T00:30:00Z", "all_day": False}],
        {"_name": "x"}, src, date(2026, 12, 31))
    assert (enemy["title"], ai["title"], webinar["title"]) == (
        "And Who is My Enemy?", "Magnifica Humanitas: Human Dignity in the Age of AI", "Learn about our programs..."), \
        "a title cut off with an ellipsis is a teaser: the talk's name is its About's first bold line; with none it stays"


def t_roads():
    features = json.loads(sample("511-features.json"))["features"]
    near = box(45.5647, -94.3183, 15)
    got = road_items(features + [dict(features[0], properties=dict(features[0]["properties"], active=False))],
                     {"_name": "Minnesota 511"}, {"trust": "official"}, near)
    assert [i["title"] for i in got] == ["MN 24 in both directions: Construction work near Clearwater"], \
        "Paynesville's closure is outside a 15-mile box; an ended report is dropped"
    assert got[0]["kind"] == "news" and got[0]["category"] == "road" and got[0]["start"] == "2026-08-10", got
    assert "Until November 20" in got[0]["blurb"] and "<" not in got[0]["blurb"]
    assert got[0]["source_url"] == "https://511mn.org/events/CARSx-129007" and got[0]["source_uid"] == "CARSx-129007"
    assert not road_items(features, {"_name": "Minnesota 511"}, {}, box(45.5647, -94.3183, 10))
    b = box(45.5647, -94.3183, 10)
    assert round(b["north"], 3) == 45.710 and round(b["west"], 3) == -94.525, b


def t_league_retries():
    real, calls, waits = fetch, [], []
    def flaky(answers):
        def f(u, timeout=None):
            calls.append(u)
            a = answers.pop(0)
            if isinstance(a, Exception):
                raise a
            return 200, a
        return f
    busy = urllib.error.HTTPError("u", 502, "Bad Gateway", {}, None)
    try:
        globals()["fetch"] = flaky([busy, TimeoutError("read"), busy, "ok"])
        assert league_fetch("u", waits.append) == "ok" and waits == [3, 10, 20] and len(calls) == 4
        globals()["fetch"] = flaky([busy, busy, busy, busy])
        try:
            league_fetch("u", waits.append)
            raise AssertionError("a fourth 502 is the school's failure")
        except urllib.error.HTTPError:
            pass
        calls.clear()
        globals()["fetch"] = flaky([urllib.error.HTTPError("u", 404, "Not Found", {}, None)])
        try:
            league_fetch("u", waits.append)
            raise AssertionError("a 404 is never retried")
        except urllib.error.HTTPError:
            assert len(calls) == 1
    finally:
        globals()["fetch"] = real


def t_kennedy_calendar():
    url = "https://kennedy.isd742.org/calendar?cal_date=2026-10-01"
    got = finalsite_calendar_items(sample("kennedy-calendar.html"), url, {"_name": "Kennedy Community School"},
                                   {"trust": "official", "own_calendar": "Kennedy Calendar"}, date(2026, 10, 1))
    titles = [i["title"] for i in got]
    assert titles == ["League of Women Voters School Board Candidate Forum", "Walkathon",
                      "School Board Meeting and Work Session", "PTO Meeting at the House",
                      "No School - MEA Conference", "Trunk or Treat"], titles
    forum, walk, _, pto, no_school, trunk = got
    # The page shows the district's calendar beside the school's: its items are marked as the district's (BP app right-host).
    assert [i.get("own_calendar") for i in got] == [None, True, None, True, None, True] and not any("marked_host" in i for i in got), got
    marked = lambda page: {i["title"]: i.get("marked_host") for i in finalsite_calendar_items(
        page, url, {"_name": "Kennedy Community School"}, {"own_calendar": "Kennedy Calendar", "calendars": {"District Calendar": "District 742"}},
        date(2026, 10, 1))}
    assert {t for t, h in marked(sample("kennedy-calendar.html")).items() if h == "District 742"} == {titles[0], titles[2]}, "a day off is News"
    assert marked(sample("kennedy-calendar.html").replace("League of Women Voters", "Kennedy"))["Kennedy School Board Candidate Forum"] is None
    # The district writes the label in double quotes since November 2026 (BP app school-search 09): the same places.
    double = sample("kennedy-calendar.html").replace("fsStyleSROnly'>", 'fsStyleSROnly">')
    read = lambda page: [i["place"] for i in finalsite_calendar_items(page, url, {"_name": "Kennedy Community School"},
                         {"own_calendar": "Kennedy Calendar"}, date(2026, 10, 1))]
    assert read(double) == [i["place"] for i in got], (read(double), got)
    # A title that says it is held elsewhere is at the place it names (inside-cards 44); one that names the school is at it.
    assert pto["place"] == "the House", "PTO Meeting at the House is at the House"
    assert read(double.replace("at the House", "at Kennedy"))[3] == "Kennedy Community School"
    assert read(double.replace("at the House", "at the school"))[3] == "Kennedy Community School"
    assert read(double.replace("at the House", "at Saint John's Prep"))[3] == "Saint John's Prep"
    assert (pto["followers_only"], pto["activity_team"], pto["activity_name"]) == (True, "kennedy", "PTO"), \
        "the PTO is for those following the school, and is the PTO's"
    assert not forum.get("followers_only") and not trunk.get("followers_only"), "a forum and Trunk or Treat are everyone's"
    assert "activity_team" not in forum and "activity_team" not in trunk, "an event naming no activity is none's"
    # The school's own words from its iCal export (Jesse, 2026-11-16: the school said yes): by title and start, a
    # repeating one by title, a day-long one by its day; one with no words, only a link, or only a link's words, keeps none.
    ics = ("BEGIN:VEVENT\r\nSUMMARY:School Board Meeting and Work Session\r\nDTSTART;TZID=America/Chicago:20261007T183000"
           "\r\nDESCRIPTION:Doors at 6\\, public welcome.\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nSUMMARY:School Board Meeting and Work Session\r\nDTSTART;TZID=America/Chicago:20261021T183000"
           "\r\nDESCRIPTION:Another night.\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nSUMMARY:Walkathon\r\nDTSTART;VALUE=DATE:20261007\r\nDESCRIPTION:K-2 8am-10am3-5 10-noon\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nSUMMARY:League of Women Voters School Board Candidate Forum\r\nDTSTART;TZID=America/Chicago:20261006T190000"
           "\r\nDESCRIPTION:View the schedule\\, watch meetings live or on demand.\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nSUMMARY:Trunk or Treat\r\nDTSTART;TZID=America/Chicago:20251030T163000\r\nRRULE:FREQ=YEARLY"
           "\r\nDESCRIPTION:Bring candy.\r\nEND:VEVENT\r\n"
           "BEGIN:VEVENT\r\nSUMMARY:PTO Meeting at the House\r\nDTSTART;TZID=America/Chicago:20261013T150000"
           "\r\nDESCRIPTION:https://example.org/pto\r\nEND:VEVENT\r\n")
    told = {i["title"]: i.get("blurb") for i in finalsite_calendar_items(
        sample("kennedy-calendar.html"), url, {"_name": "Kennedy Community School"},
        {"own_calendar": "Kennedy Calendar"}, date(2026, 10, 1), finalsite_words(ics))}
    assert told["School Board Meeting and Work Session"] == "Doors at 6, public welcome.", told
    assert (told["Walkathon"], told["Trunk or Treat"]) == ("K-2 8am-10am\n3-5 10-noon", "Bring candy."), told
    assert told["PTO Meeting at the House"] is None and told["League of Women Voters School Board Candidate Forum"] is None, told
    k = {"_name": "Kennedy Community School"}
    assert calendar_activity("Band/Choir/Orchestra Concert", k) == {"activity_team": "kennedy",
                                                                    "activity_name": "Band/Choir/Orchestra"}
    assert calendar_activity("Knowledge Bowl at Saint John's Prep 6-8 grades", k)["activity_name"] == "Knowledge Bowl"
    assert calendar_activity("Orchestra Solo/Ensemble", k)["activity_name"] == "Orchestra"
    assert calendar_activity("Art Club", k) == {"activity_team": "kennedy", "activity_name": "Art Club", "followers_only": True}
    assert calendar_activity("3rd Grade Concert", k) == {} and calendar_activity("Great Theatre-5th Grade", k) == {}
    assert SCHOOL_ONLY.search("Veterans Day Assembly") and SCHOOL_ONLY.search("Art Club")
    assert SCHOOL_ONLY.search("Grad Party Parent Meeting") and SCHOOL_ONLY.search("Kindergarten Signing Day")
    assert not SCHOOL_ONLY.search("School Board Meeting and Work Session") and not SCHOOL_ONLY.search("Winter Concert")
    assert (forum["start"], forum["end"], forum["place"]) == ("2026-10-06T19:00:00-05:00", "2026-10-06T20:30:00-05:00",
                                                             "District Administration Office"), forum
    assert (walk["start"], walk["all_day"]) == ("2026-10-07", True), walk
    assert (no_school["kind"], no_school["category"], no_school["start"], no_school["place"]) == ("news", "school", "2026-10-15", "")
    assert trunk["source_uid"] == "877919_2026-10-29T21:30:00Z_2026-10-29T23:00:00Z" and trunk["source_url"] == url
    assert trunk["place"] == walk["place"] == "Kennedy Community School", \
        "the school's own calendar is at the school, an all-day run too (its colour names the calendar)"
    assert len(finalsite_calendar_items(sample("kennedy-calendar.html"), url, CITY, {}, TODAY)) == 2, "past days dropped"


def t_tech_calendar():
    """Tech's page shows District 742's calendar beside its own; Kennedy's gives the district's (BP app nothing-scheduled 01).
    A day box names its calendar; an all-day run only by its colour."""
    url = "https://tech.isd742.org/calendar?cal_date=2026-12-01"
    tech = {"_name": "Tech High School"}
    got = finalsite_calendar_items(sample("tech-calendar.html"), url, tech,
                                   {"trust": "official", "own_calendar": "Tech Calendar", "own_calendar_only": True},
                                   date(2026, 11, 13))
    assert [(i["start"][:10], i["title"]) for i in got] == [
        ("2026-12-05", "Snowball Dance"), ("2026-12-07", "Tech Winter Week"), ("2026-12-07", "Tech Band Concert")], got
    dance, week, band = got
    assert (band["activity_team"], band["activity_name"]) == ("tech", "Band"), "the band concert is Tech's Band's"
    assert (week["all_day"], week["end"]) == (True, "2026-12-11"), week
    every = finalsite_calendar_items(sample("tech-calendar.html"), url, tech, {"own_calendar": "Tech Calendar"}, date(2026, 11, 13))
    assert {"School Board Meeting", "No School - Winter Break"} <= {i["title"] for i in every}, "without the switch, all of it"


def t_csbsju_music():
    """The music department's season page (BP app nothing-scheduled 01): each performance on campus, its year by its
    weekday, on its ensemble's row at the college whose campus it is at."""
    url = "https://www.csbsju.edu/music/events-new/"
    music = {"_name": "CSB SJU Music"}
    got = music_items(sample("csbsju-music.html"), url, music, {"trust": "official"}, date(2026, 11, 13))
    row = lambda i: (i["start"], i["title"], i["place"], i["town"], i.get("activity_team"), i.get("activity_name"))
    assert [row(i) for i in got] == [
        ("2026-11-15T15:00:00-06:00", "An Afternoon of Organ and Voice: Greg Zelek and Emily Secor", "Abbey Church",
         "Collegeville", None, None),
        ("2026-11-16T18:00:00-06:00", "Student Piano Recital", "Great Hall", "Collegeville", None, None),
        ("2026-12-04T19:30:00-06:00", "Christmas with Saint Ben’s & Saint John’s", "The Great Hall", "Collegeville", None, None),
        ("2026-12-05T14:00:00-06:00", "Christmas with Saint Ben’s & Saint John’s", "The Great Hall", "Collegeville", None, None),
        ("2026-12-06T15:00:00-06:00", "All College Choir", "The Great Hall", "Collegeville", "saint-johns", "All-College Choir"),
        ("2026-12-08T19:30:00-06:00", "Faculty Recital: Gyehyun Jung", "Stephen B. Humphrey Auditorium", "Collegeville",
         None, None),
        ("2026-12-09T19:30:00-06:00", "Wind Ensemble Winter Concert", "Escher Auditorium", "St. Joseph",
         "saint-benedict", "Wind Ensemble"),
        ("2026-12-10T19:30:00-06:00", "Jazz Ensemble", "Colman Theatre", "St. Joseph", "saint-benedict", "Jazz Ensemble"),
        ("2026-12-11T19:30:00-06:00", "Guitar Ensemble & Studio Concert", "Gertken Organ Studio", "Collegeville",
         "saint-johns", "Guitar Ensemble")], [row(i) for i in got]
    guitar = got[-1]
    assert (guitar["area"], guitar["interest"], guitar["price"], guitar["source_url"], guitar.get("source_uid")) == (
        "campus", "live_music", "Free", url, None), guitar
    assert guitar["blurb"] == "The Guitar Ensemble and Guitar Studio perform works for guitar to finish the semester."
    assert "price" not in got[2], "Christmas is ticketed: no price the page gives"
    # Spring: a tour has no place, its home concert does; Minneapolis is off campus; past events are never read.
    spring = {i["title"]: i for i in music_items(sample("csbsju-music.html"), url, music, {}, date(2027, 2, 1))}
    assert "Orchestra at Minnesota Music Educators Association (MMEA)" not in spring and "Music and Mingling" not in spring
    home = spring["Chamber Choir Home Concert"]
    assert (home["start"], home["activity_team"], home["activity_name"]) == ("2027-02-28T19:30:00-06:00", "saint-johns",
                                                                             "Chamber Choir"), home
    assert spring["Women’s Choir Concert"]["activity_name"] == "Women's Choir", "the row's own name"
    assert not [i for i in spring.values() if i["start"] < "2027-02-01"], "the season's past is gone"
    assert "Orchestra Fall Concert" not in {i["title"] for i in music_items(sample("csbsju-music.html"), url, music, {},
                                                                           date(2026, 10, 1))}, "past events, never"
    # A run over days at one time, and a time span.
    run = ('<div class="wp-block-cover"><p class="has-text-align-center has-large-font-size">Vocal Performance Workshop</p>'
           '<p class="has-text-align-center wp-block-paragraph">Thursday, October 29 – Saturday, October 31<br>7:30 PM •<br>'
           'Colman Theatre, CSB</p></div><div class="wp-block-cover"><p class="has-large-font-size">Mingle</p>'
           '<p class="has-text-align-center">Friday, February 19, 7:00-9:00 PM •<br>Great Hall, SJU</p></div>')
    vpw, mingle = music_items(run, url, music, {}, date(2026, 10, 1)) + music_items(run, url, music, {}, date(2027, 2, 1))
    assert (vpw["start"], vpw["end"], vpw["activity_name"]) == ("2026-10-29T19:30:00-05:00", "2026-10-31",
                                                                "Vocal Performance Workshop"), vpw
    assert (mingle["start"], mingle["end"]) == ("2027-02-19T19:00:00-06:00", "2027-02-19T21:00:00-06:00"), mingle


def t_abbey():
    """Saint John's Abbey's season pages (BP app watch-every-place 90): Holy Week's services and Christmas's Masses, never
    the daily prayers or the weekday Mass; last year's page still up gives nothing."""
    abbey, src = {"_name": "Saint John's Abbey"}, {"url": "https://saintjohnsabbey.org/liturgy-schedule", "trust": "official"}
    pages = {src["url"]: sample("abbey-christmas-2026.html"),  # the schedule page carries the same menu
             "https://saintjohnsabbey.org/christmas-liturgy-schedule": sample("abbey-christmas-2026.html"),
             "https://saintjohnsabbey.org/triduum": sample("abbey-triduum-2026.html")}

    def get(url, **_):
        if url not in pages:
            raise urllib.error.HTTPError(url, 404, "Not Found", {}, None)
        return 200, pages[url]

    real, globals()["fetch"] = fetch, get
    try:
        row = lambda i: (i["start"], i["title"], i["blurb"])  # noqa: E731
        week = read_abbey(src, abbey, date(2026, 3, 20))
        assert [row(i) for i in week] == [
            ("2026-04-02T20:00:00-05:00", "Mass of the Lord’s Supper",
             "Members of the congregation are invited to wash each other’s feet."),
            ("2026-04-03T15:00:00-05:00", "Celebration of the Lord’s Passion", "With Adoration of the Cross and Holy Communion."),
            ("2026-04-04T21:00:00-05:00", "Easter Vigil Mass",
             "With the Lighting of the Easter Fire, Vigil of Readings, and Blessing of the Easter Water."),
            ("2026-04-05T10:30:00-05:00", "Mass of the Lord’s Resurrection", None)], week
        assert (week[0]["place"], week[0]["town"], week[0]["source_url"]) == (
            "Abbey Church", "Collegeville", "https://saintjohnsabbey.org/triduum"), week[0]
        assert read_abbey(src, abbey, date(2027, 3, 1)) == [], "last year's page, still up"
        del pages["https://saintjohnsabbey.org/triduum"]
        assert [row(i) for i in read_abbey(src, abbey, date(2026, 12, 10))] == [
            ("2026-12-24T22:00:00-06:00", "Solemn Christmas Eucharist", None),
            ("2026-12-25T10:30:00-06:00", "Abbey Christmas Day Eucharist", None)], "no Holy Week page yet is no error"
    finally:
        globals()["fetch"] = real


def t_kennedy_news():
    got = finalsite_news_items(sample("kennedy-news.html"), "https://kennedy.isd742.org/kennedy-news",
                               {"_name": "Kennedy Community School"}, {"trust": "official"})
    assert [i["source_uid"] for i in got] == ["4558", "4557", "4554"], got
    assert got[0]["title"] == "Watch Recorded School Board Candidate Forum" and got[0]["blurb"] == "Watch the forum!"
    assert all(i["kind"] == "news" and i["category"] == "school" and "start" not in i for i in got)
    assert got[0]["source_url"].startswith("https://kennedy.isd742.org/kennedy-news/kennedy-news-stories/~board/")
    assert {i["source_name"] for i in got} == {"Kennedy Community School"}, "with no boards named, the page's place posts them"
    district = finalsite_news_items(sample("kennedy-news.html"), "u", {"_name": "Kennedy Community School"},
                                    {"boards": {"742-news-st-cloud-area-school-district-742-516": "District 742"}})
    assert {i["source_name"] for i in district} == {"District 742"}, "the district's board on Kennedy's page is the district's News"


def t_county():
    assert hcms_token(sample("stearns-home.html")) == "Bearer sample.token.not-real"
    src = {"token_page": "https://www.stearnscountymn.gov/", "trust": "official"}
    news, events = json.loads(sample("stearns-news.json")), json.loads(sample("stearns-events.json"))
    got = hcms_items(news, events, {"_name": "Stearns County"}, src, TODAY, TOWNS["st-joseph-mn"])
    assert [(i["kind"], i["title"]) for i in got] == [("news", "Offices Open October 12"),
                                                      ("event", "Park Commission Meeting")], got
    park = got[1]
    assert (park["start"], park["place"], park["area"]) == ("2026-10-14T18:00:00-05:00", "29709 Kipper Road, St Joseph", "town")
    assert got[0]["sure"] is True
    assert got[0]["blurb"] == "Monday, October 12, is Indigenous Peoples Day.", got[0]["blurb"]  # 75 characters, whole sentences
    assert news_line("Stearns County will celebrate the opening of its new Veteran Services Office in Melrose.") is None
    assert news_line("Meet in St. Joseph at the Legion for the annual pancake breakfast on Sunday morning.") is None
    assert news_line("Offices reopen at 8 a.m. Monday, Nov. 30, after the Thanksgiving holiday break.") is None
    assert news_line("Ribbon cutting Monday, Nov. 9, at noon. Drinks after.") == "Ribbon cutting Monday, Nov. 9, at noon. Drinks after."
    assert news_line("Open 8 a.m. to 4:30 p.m. Monday. A full list of observed holidays is on the county's page.") == \
        "Open 8 a.m. to 4:30 p.m. Monday."
    crime = {"items": [{"id": "x", "data": {"title": {"en": "Someone Indicted for Assault"}, "Date": {"iv": "2026-10-13T05:00:00Z"}}}]}
    assert hcms_items(crime, {}, {"_name": "Stearns County"}, src, TODAY, TOWNS["st-joseph-mn"])[0]["sure"] is False
    # "Possible quorum at meeting": a legal notice that commissioners may attend someone else's meeting, nothing for a
    # neighbour; taken out by hand on Dec 1, 10 and 25 (BP app town-data-loop, ledger 5). A meeting's own notice stays.
    quorum = lambda kind, title: {"items": [{"id": "q", "data": {"title": {"en": title}, "Date": {"iv": "2026-10-13T05:00:00Z"},
        "eventdate": {"iv": {"startDate": "2026-10-14T18:00:00Z", "endDate": "2026-10-14T20:00:00Z"}},
        "location": {"iv": {"address1": "29709 Kipper Road", "city": "St Joseph", "zip": "56374"}}}}]}
    for title in ("Notice of Possible Quorum of Stearns County Board of Commissioners", "Possible Quorum at Legislators Meet"):
        assert hcms_items(quorum("news", title), {}, {"_name": "Stearns County"}, src, TODAY, TOWNS["st-joseph-mn"]) == [], title
        assert hcms_items({}, quorum("event", title), {"_name": "Stearns County"}, src, TODAY, TOWNS["st-joseph-mn"]) == [], title
    assert len(hcms_items({}, quorum("event", "Park Commission Meeting"), {"_name": "Stearns County"}, src, TODAY,
                          TOWNS["st-joseph-mn"])) == 1, "the event case reaches the title check"
    older = hcms_items(news, {}, {"_name": "Stearns County"}, src, date(2026, 8, 21), TOWNS["st-joseph-mn"])
    assert "Public Notice of Regional Rail Authority Board Meeting" in [i["title"] for i in older]
    # Outdoor U's programs at SJU's street address land at Outdoor U (2026-11-03); the address alone stays as read.
    def at_abbey_plaza(uid, about):
        return {"id": uid, "data": {"title": {"en": "Animal Tracking"}, "description": {"en": about},
                "eventdate": {"iv": {"startDate": "2026-10-24T18:00:00Z", "endDate": "2026-10-24T20:00:00Z"}},
                "location": {"iv": {"address1": "2850 Abbey Plaza", "city": "St Joseph", "zip": "56374"}}}}
    got = hcms_items({}, {"items": [at_abbey_plaza("u", "<p>Join Saint John&#39;s Outdoor University in the Arboretum.</p>"),
                                    at_abbey_plaza("a", "<p>Vespers in the Abbey Church.</p>")]},
                     {"_name": "Stearns County"}, src, TODAY, TOWNS["st-joseph-mn"])
    assert [i["place"] for i in got] == ["Outdoor U, SJU", "2850 Abbey Plaza, St Joseph"], got
    from write_judged import plan, interest_ids
    assert plan(got[:1], [], TODAY, interest_ids())["events"][0]["row"]["place_entry_id"] == "sju"
    url = hcms_url("https://content.civicplus.com/api/content/mn-stearnscounty/", "news", 20, "data/Date/iv desc", "a eq b")
    assert url.endswith("/mn-stearnscounty/news?%24top=20&%24skip=0&%24orderby=data%2FDate%2Fiv%20desc&%24filter=a%20eq%20b"), url


LEAGUE_DAY = date(2026, 10, 15)
SCHOOLS = {"sartell": ("Sartell High School", 504, "Sartell"), "tech": ("Tech High School", 537, "St. Cloud Tech"),
           "cathedral": ("Cathedral High School", 535, "St. Cloud Cathedral"),
           "holdingford": ("Holdingford High School", 246, "Holdingford")}


def league_sample(change=lambda school, r: r):
    """The saved schedules (read 2026-10-15) as every school's listings."""
    sports, out = league_sports(sample("mshsl-page.html"), LEAGUE_DAY), []
    for school, rows in json.loads(sample("mshsl-schedules.json")).items():
        name, league_id, team = SCHOOLS[school]
        src = {"url": f"{LEAGUE}/group/{league_id}/full-schedule", "league_id": league_id, "team": team}
        out += league_listings([change(school, dict(r)) for r in rows], sports, {"_name": name}, src, LEAGUE_DAY)
    return out


def t_league():
    sports = league_sports(sample("mshsl-page.html"), LEAGUE_DAY)
    assert sorted(sports) == [128, 133, 142, 146, 153], "in season within four weeks; baseball, boys swim, music not"
    assert [sports[a][1] for a in (142, 153, 146)] == ["Girls Soccer", "Volleyball", "Girls Swim"], sports
    got, left = games(league_sample(), LEAGUE_DAY)
    rows = {i["title"]: i for i in got}
    assert list(rows) == ["Sartell Girls Soccer vs St. Cloud", "Tech Girls Swim vs Sartell",
                          "Central Lakes Conference Diving Meet", "Central Lakes Conference Swim Meet",
                          "Section 6A Girls Swim Meet"], list(rows)
    soccer = rows["Sartell Girls Soccer vs St. Cloud"]
    assert (soccer["start"], soccer["place"], soccer["town"], soccer["source_name"], soccer["area"]) == (
        "2026-10-15T19:00:00-05:00", "Sartell High School", "Sartell", "Sartell High School", "game"), soccer
    assert soccer["source_uid"] == "mshsl:142:sartell|st. cloud:2", "the second meeting this season"
    assert soccer["source_url"] == f"{LEAGUE}/group/504/full-schedule" and soccer["interest"] == "watch_sports"
    assert rows["Tech Girls Swim vs Sartell"]["source_name"] == "Tech High School", "the home school hosts"
    # The game card's teams and sport (game-card 01), the host first, as neighbours say them.
    assert soccer["game"] == {"sport": "Girls Soccer", "teams": ["Sartell", "St. Cloud"]}, soccer
    assert rows["Tech Girls Swim vs Sartell"]["game"] == {"sport": "Girls Swim", "teams": ["Tech", "Sartell"]}
    section = rows["Section 6A Girls Swim Meet"]
    assert (section["start"], section["all_day"], section["size"]) == ("2026-11-12", True, "notable"), section
    assert "game" not in section, "a meet names no two teams"
    assert (left["lower"], left["waiting"]) == (1, 4), "the JV diving meet; a vs and three TBD playoff rows"
    assert "Robbinsdale Cooper High School" in left["unplaced"] and "Upsala High School" in left["unplaced"]
    # Read only from the visitors' schedule, the home team still goes first.
    visitors = [l for l in league_sample() if l["lister"] == "Tech High School" and l["activity"] == 142]
    only = games(visitors, LEAGUE_DAY)[0]
    assert [(i["title"], i["source_name"]) for i in only] == [("Sartell Girls Soccer vs St. Cloud", "Sartell High School")]
    assert only[0]["source_uid"] == soccer["source_uid"]


def t_league_tournament_and_moves():
    home = league_sample(lambda s, r: dict(r, location="Holdingford High School") if s == "holdingford" else r)
    day = [i for i in games(home, LEAGUE_DAY)[0] if "Volleyball" in i["title"]]
    assert [(i["title"], i["start"], i["source_name"]) for i in day] == [
        ("Upsala MEA Varsity Volleyball Tournament", "2026-10-15T09:00:00-05:00", "Holdingford High School")], day
    moved = league_sample(lambda s, r: dict(r, event_date="10/16/2026", event_time="5:00 PM")
                          if r["event_date"] == "10/15/2026" and r["mshsl_activity_id"] == 142 else r)
    soccer = next(i for i in games(moved, LEAGUE_DAY)[0] if "Soccer" in i["title"])
    assert (soccer["start"], soccer["source_uid"]) == ("2026-10-16T17:00:00-05:00", "mshsl:142:sartell|st. cloud:2"), \
        "a moved game keeps its id, so the writer moves its Event"
    assert league_start(LEAGUE_DAY, "12:00 AM") == ("2026-10-15", True)



def t_league_dance_show():
    """A dance show is one Event, not a game per team and per dance (jazz and high kick are two
    league activities): "Crush Dance Show" made four "vs" Events on 2026-10-22."""
    show = [{"lister": lister, "page": f"{LEAGUE}/group/635/full-schedule", "activity": a, "family": "Dance Team",
             "sport": "Dance Team", "day": LEAGUE_DAY, "time": "10:00 AM", "team": team,
             "opponent": "Crush Dance Show", "named": bool(NAMED.search("Crush Dance Show")),
             "venue": "St. Cloud Apollo High School", "n": 1}
            for lister, team in (("Apollo High School", "St. Cloud Apollo"), ("Tech High School", "St. Cloud Tech"))
            for a in (126, 346)]
    got = games(show, LEAGUE_DAY)[0]
    assert [(i["title"], i["source_name"]) for i in got] == [("Crush Dance Show", "Apollo High School")], got


def t_league_conference_meet():
    """"CLC Dance Team" is the Central Lakes Conference's dance meet, not a team: on 2026-11-06 the league's Dec 4
    meet at Tech was five games against it, and the writer made it a team (BP app game-card 19)."""
    sports = {126: ("Dance Team", "Dance Team", "2026-11-01", "2027-02-28")}
    rows = [{"event_date": "12/04/2026", "event_time": "7:00 PM", "mshsl_activity_id": 126, "school_name": team,
             "opponent": "CLC Dance Team", "location": "St. Cloud Tech High School"}
            for team in ("St. Cloud Tech", "St. Cloud Apollo", "Sartell", "ROCORI", "Sauk Rapids-Rice")]
    day = date(2026, 11, 10)
    listings = [l for n, r in enumerate(rows) for l in league_listings(
        [r], sports, {"_name": f"School {n}"}, {"url": f"{LEAGUE}/group/{n}/full-schedule"}, day)]
    got = games(listings, day)[0]
    assert [(i["title"], i["source_name"], "game" in i) for i in got] == [
        ("CLC Dance Team", "Tech High School", False)], got

def t_league_renamed_venue():
    """The league's new name for the MAC is the same arena: its games stay on the schedule, at the place line they have."""
    sports = {132: ("Hockey", "Boys Hockey")}
    row = {"mshsl_activity_id": 132, "event_date": "10/20/2026", "event_time": "7:00 PM", "school_name": "St. Cloud",
           "opponent": "Anoka", "location": "Municipal Athletic Complex (MAC)"}
    got = games(league_listings([row], sports, {"_name": "Apollo High School"}, {"url": "u", "team": "St. Cloud Apollo"}, LEAGUE_DAY), LEAGUE_DAY)[0]
    assert [(i["title"], i["place"], i["town"]) for i in got] == [("St. Cloud Boys Hockey vs Anoka", "Municipal Athletic Complex", "St. Cloud")], got


def t_league_undecided_opponent():
    """"St. Cloud Apollo OR Little Falls" is a bracket not played out yet: the game waits, and makes
    no team (Jesse, 2026-10-26)."""
    row = {"lister": "Sartell High School", "page": f"{LEAGUE}/group/504/full-schedule", "activity": 142,
           "family": "Soccer", "sport": "Girls Soccer", "day": LEAGUE_DAY, "time": "7:00 PM", "team": "Sartell",
           "opponent": "St. Cloud Apollo OR Little Falls", "named": False, "venue": "Sartell High School", "n": 1}
    got, left = games([row], LEAGUE_DAY)
    assert got == [] and left["waiting"] == 1, (got, left)


def t_league_schedule_line():
    def school(s, e, t):
        return [{"listing": l} for l in league_sample() if l["lister"] == e["_name"]]
    def down(*_):
        raise TimeoutError("the league took too long")
    entries = [{"_name": n, "sources": [{"url": "u", "reader": "mshsl"}]} for n in ("Tech High School", "Sartell High School")]
    items, summary = read_all(entries, LEAGUE_DAY, {"mshsl": school})
    line = items[-1]
    assert line == {"kind": "schedule", "uid_prefix": "mshsl:", "from": "2026-10-15", "through": "2026-11-12",
                    "sources": ["Sartell High School", "Tech High School"]}, line
    assert [s["reader"] for s in summary] == ["mshsl", "mshsl", "games"] and "outside 20 miles" in summary[-1]["note"]
    items, _ = read_all(entries, LEAGUE_DAY, {"mshsl": lambda s, e, t: down() if e["_name"] == "Tech High School" else school(s, e, t)})
    assert not [i for i in items if i["kind"] == "schedule"], "a school not read: no game is called off this morning"
    assert any(i["title"] == "Sartell Girls Soccer vs St. Cloud" for i in items), "the other school's games still come"
    # A school whose schedule shows 0 games is left off the line, so its games stay; the others' still go.
    items, summary = read_all(entries, LEAGUE_DAY, {"mshsl": lambda s, e, t: [] if e["_name"] == "Tech High School" else school(s, e, t)})
    assert items[-1]["kind"] == "schedule" and items[-1]["sources"] == ["Sartell High School"], items[-1]
    assert "0 games" in summary[0]["note"], summary[0]
    items, _ = read_all(entries, LEAGUE_DAY, {"mshsl": lambda *_: []})
    assert not [i for i in items if i["kind"] == "schedule"], "no school showed a game: nothing is called off"


def t_parts():
    """Timed parts on a fake clock against a slow league and slow Bound calendars: each part reads
    what it can, the next reads the rest from what the last saved, each source once, and the games
    and the one jazz festival three schools list are one long read's."""
    import run
    clock, reads = type("Clock", (), {"t": 0.0, "monotonic": lambda self: self.t})(), []
    jazz = ("BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:20261120T190000\r\nGEO:45.570271;-94.210471\r\n"
            "LOCATION:St. Cloud Tech High School Performing Arts Center\r\nSTATUS:CONFIRMED\r\n"
            "SUMMARY:Jazzband: Central Lakes Jazz Festival (Varsity)\r\nUID:j1\r\nURL:https://gobound.com/direct/comps/j1/show"
            "\r\nX-BND-ACTIVITYKEY:jazzband\r\nX-BND-ACTIVITYLEVEL:Varsity\r\nX-BND-ACTIVITYNAME:Jazz Band\r\nEND:VEVENT\r\n")

    def slow(read):
        def reader(s, e, t):
            reads.append(s["url"])
            clock.t += 100
            return read(s, e, t)
        return reader
    readers = {"mshsl": slow(lambda s, e, t: [{"listing": l} for l in league_sample() if l["lister"] == e["_name"]]),
               "gobound": slow(lambda s, e, t: bound_items(jazz, e, s, t))}
    entries = [{"_name": n, "sources": [{"url": f"{r}:{n.split()[0]}", "reader": r, "trust": "official"}]}
               for r, names in (("mshsl", ("Tech High School", "Sartell High School", "Cathedral High School")),
                                ("gobound", ("Apollo High School", "Tech High School", "Sartell High School")))
               for n in names]
    whole, was = read_all(entries, LEAGUE_DAY, readers)[0], run.time
    try:
        run.time, saved, parts = clock, {}, []
        while len(saved) < len(entries) and len(parts) < 5:
            n = len(reads)
            items, _ = read_all(entries, LEAGUE_DAY, readers, saved, deadline(2))
            parts.append(reads[n:])
            saved = json.loads(json.dumps(saved, default=str))  # the part's file
    finally:
        run.time = was
    assert parts == [["mshsl:Tech", "mshsl:Sartell"], ["mshsl:Cathedral", "gobound:Apollo"],
                     ["gobound:Tech", "gobound:Sartell"]], parts
    assert [i["source_name"] for i in items if "Jazz" in i.get("title", "")] == ["Tech High School"], "one festival, its venue's"
    assert items == whole and items[-1]["kind"] == "schedule", "the same games and schedule line as one long read"
    # One Bound calendar down: a game it alone holds may stand under another school, so no Bound game is called off.
    lines = lambda items: [i["uid_prefix"] for i in items if i["kind"] == "schedule"]
    def down(s, e, t):
        if s["url"] == "gobound:Tech":
            raise OSError("down")
        return bound_items(jazz, e, s, t)
    assert lines(whole) == ["bound:"] * 3 + ["mshsl:"], lines(whole)
    assert lines(read_all(entries, LEAGUE_DAY, {**readers, "gobound": down})[0]) == ["mshsl:"], "one calendar down"


def t_league_river_lakes_hosts():
    """River Lakes Arena is the River Lakes co-op's home rink, in ROCORI's district (BP app data-audit 05, GM-02). Albany's
    league page lists those games from the visitor's side and ROCORI's from River Lakes': River Lakes goes first."""
    row = lambda lister, team, them: {
        "lister": lister, "page": f"{LEAGUE}/group/1/full-schedule", "activity": 133, "family": "Hockey",
        "sport": "Girls Hockey", "day": LEAGUE_DAY + timedelta(3), "time": "7:00 PM", "team": team, "opponent": them,
        "named": False, "venue": "River Lakes Arena", "n": 1}
    away = dict(row("ROCORI High School", "River Lakes", "Willmar"), venue="Willmar Civic Center", day=LEAGUE_DAY + timedelta(5))
    got = games([row("Albany High School", "Bemidji", "River Lakes"), row("ROCORI High School", "River Lakes", "Bemidji"), away],
                LEAGUE_DAY)[0]
    assert [(i["title"], i["game"]["teams"], i["blurb"], i["source_name"]) for i in got] == [
        ("River Lakes Girls Hockey vs Bemidji", ["River Lakes", "Bemidji"], "Varsity girls hockey: River Lakes hosts Bemidji.",
         "ROCORI High School")], got


def t_league_school_rinks_have_a_home_team():
    """Sauk Rapids Arena East is Sauk Rapids-Rice's home rink and Scheels Sartell's, but NEARBY named no school for either: the
    first school in the alphabet went first, its visitors as hosts, in 4 games of Jan 2027 (BP app watch-every-place 76)."""
    listers = {"River Lakes": "Albany High School", "St. Cloud": "Apollo High School", "Sartell": "Sartell High School",
               "Sauk Rapids-Rice": "Sauk Rapids-Rice High School", "Sartell/Sauk Rapids": "Sauk Rapids-Rice High School"}

    def game(venue, visitors, home, activity=132, sport="Boys Hockey"):
        both = [{"lister": listers[us], "page": listers[us], "activity": activity, "family": "Hockey", "sport": sport, "day": LEAGUE_DAY,
                 "time": "7:00 PM", "team": us, "opponent": them, "named": False, "venue": venue, "n": 1}
                for us, them in ((visitors, home), (home, visitors))]
        i = games(both, LEAGUE_DAY)[0][0]
        return i["title"], i["blurb"], i["source_name"], i["source_url"]
    east, scheels = "Sauk Rapids Arena East", "Scheels Athletic Complex"
    assert game(east, "River Lakes", "Sauk Rapids-Rice") == (
        "Sauk Rapids Boys Hockey vs River Lakes", "Varsity boys hockey: Sauk Rapids-Rice hosts River Lakes.", *["Sauk Rapids-Rice High School"] * 2)
    assert game(scheels, "St. Cloud", "Sartell") == (
        "Sartell Boys Hockey vs St. Cloud", "Varsity boys hockey: Sartell hosts St. Cloud.", *["Sartell High School"] * 2)
    # Two schools' one girls' team, on the other school's ice.
    assert game(east, "River Lakes", "Sartell/Sauk Rapids", 133, "Girls Hockey")[::2] == ("Sartell Girls Hockey vs River Lakes", "Sauk Rapids-Rice High School")
    # Two teams from elsewhere: a lent rink hosts nothing (83).
    assert game(scheels, "River Lakes", "St. Cloud")[2] != "Sartell High School"


def t_league_quad_is_a_meet():
    """Sauk Rapids-Rice's league page lists its wrestling quad as the opponent, "Sauk Rapids-Rice Wrestling Quad" (Dec 15):
    a meet, not a game against a team of that name (BP app data-audit 05, GM-07)."""
    sports = {154: ("Wrestling", "Wrestling", "2026-11-16", "2027-03-07")}
    rows = [{"mshsl_activity_id": 154, "event_date": "12/15/2026", "event_time": "5:00 PM", "school_name": "Sauk Rapids-Rice",
             "opponent": "Sauk Rapids-Rice Wrestling Quad", "location": "Sauk Rapids-Rice High School"}]
    listings = league_listings(rows, sports, {"_name": "Sauk Rapids-Rice High School"},
                               {"url": f"{LEAGUE}/group/506/full-schedule"}, date(2026, 11, 29))
    got = games(listings, date(2026, 11, 29))[0]
    assert [(i["title"], "game" in i) for i in got] == [("Sauk Rapids-Rice Wrestling Quad", False)], got


def t_league_meet_is_its_hosts_followers():
    """A meet nearby showed to everyone, where a game shows only to its teams' followers: on 2026-12-17 a neighbour who
    follows no school got "Triangular: Wrestling" twice within three cards, from Royalton's and Kimball's schools (BP app
    town-feed 93). A meet is its host school's followers', by the host's team; a playoff meet and a game stay as they
    were; a school whose entry gives no league team name is no one's to follow, so its meet stays everyone's."""
    mark = lambda i: (i.get("followers_only"), i.get("activity_team"))
    rows = {i["title"]: i for i in games(league_sample(), LEAGUE_DAY)[0]}
    assert mark(rows["Central Lakes Conference Swim Meet"]) == (True, "sartell"), rows["Central Lakes Conference Swim Meet"]
    assert rows["Central Lakes Conference Swim Meet"]["activity_name"] == "Girls Swim", "its sport, for a team's followers"
    assert mark(rows["Section 6A Girls Swim Meet"]) == (None, None), "a playoff meet is everyone's"
    assert mark(rows["Sartell Girls Soccer vs St. Cloud"]) == (None, None), "a game goes by its two teams"
    sports = {154: ("Wrestling", "Wrestling", "2026-11-16", "2027-03-07")}
    tri = [{"mshsl_activity_id": 154, "event_date": "12/15/2026", "event_time": "5:00 PM", "school_name": "Kimball Area",
            "opponent": "Triangular", "location": "Kimball Area High School"}]
    read = lambda src: games(league_listings(tri, sports, {"_name": "Kimball Area High School"},
                                             {"url": f"{LEAGUE}/group/284/full-schedule", **src}, date(2026, 11, 29)),
                             date(2026, 11, 29))[0]
    assert [(i["title"], *mark(i), i["activity_name"]) for i in read({"team": "Kimball Area"})] == [
        ("Wrestling Triangular", True, "kimball", "Wrestling")]
    assert [mark(i) for i in read({})] == [(None, None)], "no league team name: nobody could follow it"
    prep = [dict(tri[0], school_name="St. John's Prep", location="Guild Hall")]
    got = games(league_listings(prep, sports, {"_name": "St. John's Prep"}, {"url": "u", "team": "St. John's Prep"},
                                date(2026, 11, 29)), date(2026, 11, 29))[0]
    assert [mark(i) for i in got] == [(True, "st-johns-prep")], got
    # Royalton lists Kimball's triangular too: it is Royalton's followers' as well (town-feed 95).
    roy = league_listings([dict(tri[0], school_name="Royalton")], sports, {"_name": "Royalton High School"},
                          {"url": "u", "team": "Royalton"}, date(2026, 11, 29))
    kim = league_listings(tri, sports, {"_name": "Kimball Area High School"}, {"url": "u", "team": "Kimball Area"},
                          date(2026, 11, 29))
    both = games(kim + roy, date(2026, 11, 29))[0]
    assert [(i["activity_team"], i["meet_teams"]) for i in both] == [("kimball", ["kimball", "royalton"])], both
    assert [i["meet_teams"] for i in read({"team": "Kimball Area"})] == [["kimball"]], "its host alone"


def t_league_dual_is_no_team():
    """The league lists a wrestling dual with "Dual" as the opponent, and a duals day by its name: the reader made
    "Royalton Wrestling vs Dual" and "Tech Wrestling vs Kiffmeyer Duels" (BP app town-feed 94). A dual beside the
    school's own row for it (Royalton and Kimball, Jan 12) is that game; alone (Royalton and Holdingford, Jan 5) it is
    a meet; Kiffmeyer Duels is a meet. The meet alone read "Dual: Wrestling" in the Town feed and was renamed by hand on
    2026-12-22: a name that is only the kind of meet has its sport in front, "Wrestling Dual"; a meet with a name of its own
    keeps its sport after it."""
    sports = {154: ("Wrestling", "Wrestling", "2026-11-16", "2027-03-07")}
    day = date(2026, 12, 21)

    def read(rows):
        out = []
        for school, team, opponent, date_, venue in rows:
            out += league_listings([{"mshsl_activity_id": 154, "event_date": date_, "event_time": "6:00 PM",
                                     "school_name": team, "opponent": opponent, "location": venue}],
                                   sports, {"_name": school}, {"url": "u", "team": team}, day)
        return [(i["title"], "game" in i) for i in games(out, day)[0]]
    roy, kim, hold = "Royalton High School", "Kimball Area High School", "Holdingford High School"
    assert read([(kim, "Kimball Area", "Dual", "01/12/2027", roy), (roy, "Royalton", "Dual", "01/12/2027", roy),
                 (kim, "Kimball Area", "Royalton/Upsala", "01/12/2027", roy),
                 (roy, "Royalton/Upsala", "Kimball Area", "01/12/2027", roy)]) == [
        ("Royalton-Upsala Wrestling vs Kimball", True)], "Jan 12: the game alone"
    assert read([(hold, "Holdingford", "Dual", "01/05/2027", roy), (roy, "Royalton", "Dual", "01/05/2027", roy)]) == [
        ("Wrestling Dual", False)], "Jan 5: one meet, no team called Dual, its sport in front (town data loop 515)"
    assert read([(roy, "Royalton", "Dual", "01/05/2027", roy), (roy, "Royalton", "Dual", "01/05/2027", roy),
                 (roy, "Royalton", "Kimball JV", "01/05/2027", roy)]) == [("Wrestling Dual", False)], \
        "a double dual beside a JV row is still the meet"
    assert read([(s, t, "Kiffmeyer Duels", "01/09/2027", "St. Cloud Tech High School") for s, t in (
        ("Apollo High School", "St. Cloud Apollo"), ("Tech High School", "St. Cloud Tech"))]) == [
        ("Kiffmeyer Duels: Wrestling", False)]


def t_bound_two_varsity_games_one_day():
    """Bound posted St. Cloud's JV hockey at Roseau (Jan 9, 11 AM) as varsity beside the varsity game at 1 PM; the
    league lists one varsity game that day (BP app data-audit 05, GM-05). Two varsity games of one activity between the
    same two schools on one day: the earlier is the JV."""
    def ev(uid, start, name="Hockey\\, Boys"):
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:{start}\r\nGEO:48.846;-95.762\r\n"
                f"LOCATION:Roseau Memorial Arena\r\nSTATUS:CONFIRMED\r\nSUMMARY:Hockey\\, Boys: St. Cloud vs Roseau (Varsity)\r\n"
                f"UID:{uid}\r\nX-BND-ACTIVITYKEY:hockey\r\nX-BND-ACTIVITYLEVEL:Varsity\r\n"
                f"X-BND-ACTIVITYNAME:{name}\r\nEND:VEVENT\r\n")
    # Bound names the 1 PM game's activity "Boys Hockey", the 11 AM one's "Hockey, Boys" (Nov 30's feed).
    got = bound_items(ev("j1", "20270109T110000") + ev("j2", "20270109T130000", "Boys Hockey"), {"_name": "Apollo High School"},
                      {"url": "u"}, date(2026, 11, 29))
    assert [(i["title"], i["game"]["sport"], i["blurb"]) for i in got if "game" in i] == [
        ("Roseau Boys Hockey vs St. Cloud · JV", "Boys Hockey · JV", "JV boys hockey: Roseau hosts St. Cloud."),
        ("Roseau Boys Hockey vs St. Cloud", "Boys Hockey", "Varsity boys hockey: Roseau hosts St. Cloud.")], got


def t_league_collegeville_and_rocori_gyms():
    """St. John's Prep plays at home in Guild Hall, ROCORI in its middle school gym, the holiday tournament at SJU's
    Sexton Arena: none was on the list, and Bound leaves a nearby varsity game to the league, so none came in (BP app
    data-audit 05, GM-01: St. John's Prep vs Kimball, Dec 8)."""
    row = lambda lister, team, them, venue: {
        "lister": lister, "page": f"{LEAGUE}/group/542/full-schedule", "activity": 120, "family": "Basketball",
        "sport": "Boys Basketball", "day": LEAGUE_DAY + timedelta(3), "time": "7:15 PM", "team": team, "opponent": them,
        "named": False, "venue": venue, "n": 1}
    got, left = games([row("St. John's Prep", "St. John's Prep", "Kimball Area", "Guild Hall"),
                       row("ROCORI High School", "ROCORI", "Big Lake", "ROCORI Middle School"),
                       row("ROCORI High School", "ROCORI", "Delano", "ROCORI High School, ROCORI Middle School"),
                       row("Sartell High School", "Sartell", "Albany", "St. John's University, Sexton Arena"),
                       row("ROCORI High School", "ROCORI", "Cathedral", "St. John's University Donald McNeely Spectrum"),
                       dict(row("Albany High School", "Albany", "Foley", "Albany Area Gymnastics Association"),
                            family="Gymnastics", sport="Gymnastics", activity=124)], LEAGUE_DAY)
    assert not left["unplaced"], left["unplaced"]
    assert [(i["title"], i["town"]) for i in got] == [
        ("ROCORI Boys Basketball vs Big Lake", "Cold Spring"),
        ("ROCORI Boys Basketball vs Cathedral", "Collegeville"), ("ROCORI Boys Basketball vs Delano", "Cold Spring"),
        ("ROCORI-Albany Gymnastics vs Foley", "Albany"),
        ("Sartell Boys Basketball vs Albany", "Collegeville"),
        ("St. John's Prep Boys Basketball vs Kimball", "Collegeville")], got
    assert got[-1]["source_name"] == "St. John's Prep" and got[-1]["blurb"] == "Varsity boys basketball: St. John's Prep hosts Kimball."


def t_a_games_title_names_both_teams():
    """Every game names its home team, then its visitors, however long (Jesse, 2026-12-24: "always"; BP app
    event-of-the-day 03). On Dec 22 the Event of the day read "Boys Hockey vs Princeton", with no word of who hosted."""
    for teams, sport, level, want in [
            (["Sauk Rapids-Rice", "Princeton"], "Boys Hockey", "", "Sauk Rapids Boys Hockey vs Princeton"),
            # A co-op gives up its later towns, both teams' (River Lakes was left out here: data-audit 05, GM-07).
            (["River Lakes", "Buffalo-Annandale-Maple Lake"], "Girls Hockey", "", "River Lakes Girls Hockey vs Buffalo"),
            (["River Lakes", "Cloquet-Esko-Carlton"], "Girls Hockey", "", "River Lakes Girls Hockey vs Cloquet"),
            (["Sartell-Sauk Rapids", "Litchfield-Dassel-Cokato"], "Girls Hockey", "", "Sartell Girls Hockey vs Litchfield"),
            # Away, the other school hosts and goes first; past 40 nothing more goes.
            (["Pequot Lakes", "Minneapolis North"], "Girls Basketball", "", "Pequot Lakes Girls Basketball vs Minneapolis North"),
            (["Detroit Lakes", "Sauk Rapids-Rice"], "Boys Basketball", "C2-squad",
             "Detroit Lakes Boys Basketball vs Sauk Rapids · C2-squad"),
            (["Sauk Rapids-Rice MS", "Willmar MS"], "Girls Basketball", "8th Grade", "Sauk Rapids Girls Basketball vs Willmar · 8th"),
            (["Heritage Christian Maple Grove", "Cass Lake"], "Boys Basketball", "", "Heritage Christian Boys Basketball vs Cass Lake"),
            (["Totino-Grace", "St. Cloud"], "Boys Hockey", "JV", "Totino-Grace Boys Hockey vs St. Cloud · JV"),
            (["Paynesville Area-EVW", "Albany"], "Gymnastics", "JV", "Paynesville Gymnastics vs Albany · JV"),
            # One that fits keeps its co-op whole.
            (["Eden Valley-Watkins", "Foley"], "Volleyball", "", "Eden Valley-Watkins Volleyball vs Foley")]:
        got = game_title(teams, sport, level)
        assert got == want, (got, want)
    night = "Saint John's University Basketball vs University of Wisconsin-Eau Claire (Senior Night)"
    assert campus_game(night, "Collegeville, Minn., Sexton Arena", "SJU Athletics")[0] == \
        "SJU Basketball vs University of Wisconsin-Eau Claire: Senior Night", "a named game keeps its name"


def t_bound_second_game_same_level_same_day():
    """Sartell's two 7th grade teams play Willmar back to back, 4:15 and 5:15 PM: two real games under one title (BP
    app data-audit 05, GM-09). The later one says so."""
    def ev(uid, start):
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:{start}\r\nGEO:45.6;-94.2\r\n"
                f"LOCATION:Sartell Middle School Gym\r\nSTATUS:CONFIRMED\r\nSUMMARY:Basketball\\, Girls: Willmar vs Sartell (7th Grade)\r\n"
                f"UID:{uid}\r\nX-BND-ACTIVITYKEY:basketball\r\nX-BND-ACTIVITYLEVEL:7th Grade\r\n"
                f"X-BND-ACTIVITYNAME:Basketball\\, Girls\r\nEND:VEVENT\r\n")
    got = bound_items(ev("m2", "20261208T171500") + ev("m1", "20261208T161500"), {"_name": "Sartell High School"},
                      {"url": "u"}, date(2026, 12, 1))
    assert sorted((i["start"][11:16], i["title"], i["game"]["sport"]) for i in got if "game" in i) == [
        ("16:15", "Sartell Girls Basketball vs Willmar · 7th", "Girls Basketball · 7th Grade"),
        ("17:15", "Sartell Girls Basketball vs Willmar · 7th, Game 2", "Girls Basketball · 7th Grade, Game 2")], got


def t_bound_level_only_in_description():
    """CSB's holiday tournament on Cathedral's calendar (Dec 30): Bound left the level field empty and said "Junior
    Varsity" only in the DESCRIPTION and the title's brackets, which it cuts off at times ("(Junior Vars"). Four JV games
    read as varsity (BP app town data loop, ledger row 305). Varsity there stays unsaid."""
    def ev(uid, start, teams, summary_end, level_word):
        return (f"BEGIN:VEVENT\r\nDESCRIPTION:{level_word} Basketball\\, Girls - {teams}\r\n"
                f"DTSTART;TZID=America/Chicago:{start}\r\nGEO:45.5617;-94.3194\r\nLOCATION:College of St. Benedict\r\n"
                f"STATUS:CONFIRMED\r\nSUMMARY:Basketball\\, Girls: {teams}{summary_end}\r\nUID:{uid}\r\n"
                f"X-BND-ACTIVITYKEY:basketball\r\nX-BND-ACTIVITYLEVEL:\r\nX-BND-ACTIVITYNAME:Basketball\\, Girls\r\nEND:VEVENT\r\n")
    got = bound_items(ev("c1", "20261230T151500", "Albany vs Sartell", " (Junior Varsity)", "Junior Varsity")
                      + ev("c2", "20261230T113000", "Benilde-St. Margaret's vs Proctor", " (Junior Vars", "Junior Varsity"),
                      {"_name": "Cathedral High School"}, {"url": "u"}, date(2026, 12, 19))
    assert sorted((i["start"][11:16], i["title"].endswith("· JV"), i["game"]["sport"], i["blurb"].split(":")[0])
                  for i in got if "game" in i) == [
        ("11:30", True, "Girls Basketball · JV", "JV girls basketball"),
        ("15:15", True, "Girls Basketball · JV", "JV girls basketball")], got


def t_a_game_is_its_own_schools():
    """Whose teams play (ours), and a game's host and link are a playing school's or its gym's, never a third school's whose
    list holds it (BP app watch-every-place 77; the games are Dec 29 and 30, 2026's)."""
    names = lambda *teams: [e["_name"] for e in ours(teams)]
    for away in (("Spring Lake Park", "Duluth East"), ("Dawson-Boyd", "Hope Academy"), ("Pequot Lakes", "Minneapolis North"),
                 ("St. Cloud State", "Bemidji State"), ("North", "South St. Paul"), ("Bloomington Kennedy", "Northern Lakes")):
        assert names(*away) == [], (away, names(*away))
    for team, school in (("Albany", "Albany"), ("Holdingford", "Holdingford"), ("Royalton", "Royalton"), ("Kimball Area", "Kimball Area"),
                         ("Eden Valley-Watkins", "Eden Valley-Watkins"), ("Royalton/Upsala", "Royalton"), ("Paynesville Area-EVW", "Eden Valley-Watkins"),
                         ("ROCORI MS", "ROCORI"), ("Sartell/Sauk Rapids", "Sartell"), ("St. Cloud", "Apollo"), ("St. Cloud/ROCORI", "Apollo")):
        assert names("Goodhue", team)[:1] == [f"{school} High School"], (team, names(team))
    assert "ROCORI High School" in names("River Lakes") and names("St. John's Prep") == ["St. John's Prep"]
    assert names("Kennedy Community MS") == ["Kennedy Community School"] and names("North Junior High") == ["North Junior High"]
    assert names("Saint John's") and names("Saint Benedict") and names("St. Cloud Norsemen") and names("St. Joseph Joes")
    assert names("Bemidji", "Sartell", "Albany") == ["Sartell High School", "Albany High School"], "the first team's first"

    day = date(2026, 12, 29)
    row = lambda lister, team, opponent, venue: {
        "lister": lister, "page": f"{LEAGUE}/{lister}", "activity": 120, "family": "Basketball", "sport": "Boys Basketball",
        "day": day, "time": "7:00 PM", "team": team, "opponent": opponent, "named": False, "venue": venue, "n": 1}
    read = lambda *rows: [(i["source_name"], i["source_url"].rsplit("/", 1)[1]) for i in games(list(rows), day)[0]]
    scsu = lambda lister: row(lister, "Montevideo", "Sauk Rapids-Rice", "St Cloud State University")
    assert read(scsu("Cathedral High School"), scsu("Sauk Rapids-Rice High School")) == [("Sauk Rapids-Rice High School",) * 2]
    own = [row("Cathedral High School", "St. Cloud Cathedral", t, "Cathedral") for t in ("Pierz", "Foley")]
    alone = games([scsu("Cathedral High School"), *own], day)[0][0]
    assert (alone["source_name"], alone["source_url"]) == ("Sauk Rapids-Rice High School", f"{LEAGUE}/group/506/full-schedule"), alone
    gym = lambda lister: row(lister, "Albany", "Goodhue", "Sartell High School")
    assert read(gym("Sartell High School"), gym("Albany High School")) == [("Albany High School",) * 2] == read(gym("Albany High School")), \
        "a gym lent to two other schools hosts nothing: the host and the link are a team's that plays"
    # ROCORI vs St. Croix Prep in St. John's Prep's gym, on both schools' lists or the Prep's alone; its own game there is its own.
    hall = lambda lister, team="ROCORI", them="St. Croix Prep": row(lister, team, them, "Guild Hall")
    assert read(hall("St. John's Prep"), hall("ROCORI High School")) == [("ROCORI High School",) * 2]
    assert read(hall("St. John's Prep"))[0][0] == "ROCORI High School"
    assert read(hall("St. John's Prep", "St. John's Prep", "ROCORI"), hall("ROCORI High School", "ROCORI", "St. John's Prep")) == [("St. John's Prep",) * 2]

    def ev(uid, act, teams, place, level="Junior Varsity"):
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:20261230T190000\r\nGEO:45.55;-94.15\r\nLOCATION:{place}\r\n"
                f"SUMMARY:{act}: {teams} ({level})\r\nUID:{uid}\r\nX-BND-ACTIVITYKEY:{act.lower()}\r\nX-BND-ACTIVITYLEVEL:{level}\r\n"
                f"X-BND-ACTIVITYNAME:{act}\r\nEND:VEVENT\r\n")
    entry = {e["_name"]: e for e in load(find_root(Path(__file__).resolve().parent))[0]}
    cal = lambda school, *evs: [i for i in bound_items("".join(evs), entry[school], {"url": "u"}, day) if "game" in i]
    who = lambda items: [(i["source_name"], i["activity_team"]) for i in items]
    at_state = ev("m", "Basketball", "Montevideo vs Sauk Rapids-Rice", "St Cloud State University Halenbeck Hall")
    busy = [ev(f"c{n}", "Basketball", f"{t} vs St. Cloud Cathedral", "Cathedral Gym") for n, t in enumerate(("Pierz", "Foley", "Milaca"))]
    lent = cal("Cathedral High School", at_state, *busy)
    assert who(lent) == [("Sauk Rapids-Rice High School", "sauk-rapids-rice")] + [("Cathedral High School", "cathedral")] * 3, who(lent)
    both = one_each([dict(i) for i in lent[:1] + cal("Sauk Rapids-Rice High School", at_state)])
    assert who(both) == [("Sauk Rapids-Rice High School", "sauk-rapids-rice")] and "lent" not in both[0], "one game, its own school's copy"
    in_gym = cal("Cathedral High School", ev("g", "Basketball", "Montevideo vs Sauk Rapids-Rice", "St. Cloud Cathedral High School North Gym"), *busy)
    assert who(in_gym)[0] == ("Sauk Rapids-Rice High School", "sauk-rapids-rice"), "a gym lent to two other schools hosts nothing"
    alone = cal("Cathedral High School", ev("g", "Basketball", "Montevideo vs Sauk Rapids-Rice", "St. Cloud Cathedral High School North Gym"))
    assert who(alone) == [("Sauk Rapids-Rice High School", "sauk-rapids-rice")], "nor when it is that calendar's only game"
    # ROCORI's gymnasts compete as Albany: its calendar's Albany meets stay ROCORI's, for those who follow it.
    coop = cal("ROCORI High School", ev("r1", "Gymnastics", "Albany vs Maple Lake", "Maple Lake Gym"), ev("r2", "Gymnastics", "Albany vs Annandale", "Annandale Gym"))
    assert who(coop) == [("ROCORI High School", "rocori")] * 2, who(coop)


def t_a_shared_team_names_both_schools():
    """ROCORI's gymnasts compete as Albany, and the page said "Albany vs Little Falls" with no ROCORI on it (Jesse,
    2027-01-01; BP app game-card 54). Both readers name the team for both schools, in that sport alone; the id stays
    made of the league's names, so the live Event is kept and not doubled."""
    day = date(2027, 1, 8)
    row = lambda sport, team, them, venue, **more: {
        "lister": "Albany High School", "page": f"{LEAGUE}/group/8/full-schedule", "activity": 131, "family": sport,
        "sport": sport, "day": day, "time": "6:00 PM", "team": team, "opponent": them, "named": False, "venue": venue, "n": 1, **more}
    got = {i["source_uid"]: i for i in games([row("Gymnastics", "Albany", "Little Falls", "Albany High School"),
                                              row("Wrestling", "Albany", "Foley", "Albany High School", activity=137)], day)[0]}
    meet, other = got["mshsl:131:albany|little falls:1"], got["mshsl:137:albany|foley:1"]
    assert (meet["title"], meet["blurb"], meet["source_name"], meet["game"]["teams"]) == (
        "ROCORI-Albany Gymnastics vs Little Falls", "Varsity gymnastics: ROCORI-Albany hosts Little Falls.",
        "Albany High School", ["ROCORI-Albany", "Little Falls"]), meet
    assert (other["title"], other["game"]["teams"]) == ("Albany Wrestling vs Foley", ["Albany", "Foley"]), other

    def ev(uid, teams, place, level, act="Gymnastics, Girls"):
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:20270119T180000\r\nGEO:45.26;-94.12\r\nLOCATION:{place}\r\n"
                f"SUMMARY:{act}: {teams} ({level})\r\nUID:{uid}\r\nX-BND-ACTIVITYKEY:{act.lower()}\r\nX-BND-ACTIVITYLEVEL:{level}\r\n"
                f"X-BND-ACTIVITYNAME:{act}\r\nEND:VEVENT\r\n")
    entry = {e["_name"]: e for e in load(find_root(Path(__file__).resolve().parent))[0]}["ROCORI High School"]
    got = [i for i in bound_items(ev("v", "Albany vs Annandale", "Annandale High School", "Varsity")
                                  + ev("j", "Albany vs Annandale", "Annandale High School", "Junior Varsity")
                                  + ev("b", "Albany vs ROCORI", "ROCORI High School", "Junior Varsity", "Basketball, Girls"),
                                  entry, {"url": "u"}, day) if "game" in i]
    assert [(i["title"], i["game"]["teams"], i["source_name"], i["activity_team"]) for i in got] == [
        ("Annandale Gymnastics vs ROCORI-Albany", ["Annandale", "ROCORI-Albany"], "ROCORI High School", "rocori"),
        ("Annandale Gymnastics vs ROCORI · JV", ["Annandale", "ROCORI-Albany"], "ROCORI High School", "rocori"),
        ("ROCORI Girls Basketball vs Albany · JV", ["ROCORI", "Albany"], "ROCORI High School", "rocori")], got


def t_a_meet_at_st_cloud_state_is_a_school_that_plays():
    """Bound puts St. Cloud State's days on Cathedral's calendar with no level (BP app watch-every-place 98)."""
    day = date(2027, 1, 2)
    entry = {e["_name"]: e for e in load(find_root(Path(__file__).resolve().parent))[0]}

    def ev(uid, title, level="", act="Knowledge Bowl", place="St Cloud State University"):
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:20270225T083000\r\nGEO:45.55;-94.15\r\nLOCATION:{place}\r\n"
                f"SUMMARY:{act}: {title} (Varsity)\r\nUID:{uid}\r\nX-BND-ACTIVITYKEY:{act.lower().replace(' ', '')}\r\n"
                f"X-BND-ACTIVITYLEVEL:{level}\r\nX-BND-ACTIVITYNAME:{act}\r\nEND:VEVENT\r\n")
    cal = lambda school, *evs: [i for i in bound_items("".join(evs), entry[school], {"url": "u"}, day) if i["kind"] != "schedule"]
    who = lambda items: [(i["title"], i["source_name"], i["activity_team"]) for i in one_each([dict(i) for i in items])]
    theirs, ours_ = cal("Cathedral High School", ev("s1", "Subregions")), cal("Sartell High School", ev("s1", "Subregions", "Varsity"))
    want = [("Subregions", "Sartell High School", "sartell")]
    assert who(theirs + ours_) == want == who(ours_ + theirs), who(theirs + ours_)
    # Its own fencing tournament there, and a meet at its own school, stay its own.
    blitz = cal("Cathedral High School", ev("n1", "Nyx Blitz Tournament", act="Fencing", place="St Cloud State University Halenbeck Hall"))
    assert [w[1] for w in who(blitz)] == ["Cathedral High School"], who(blitz)
    home = [cal(s, ev("k1", "Cathedral Knowledge Bowl Meet", place="St. Cloud Cathedral High School Commons"))
            for s in ("Sartell High School", "Cathedral High School")]
    assert [w[1] for w in who(home[0] + home[1])] == ["Cathedral High School"], who(home[0] + home[1])


def t_nearby_hosts_are_registry_schools():
    names ={e["_name"]: s for e in load(find_root(Path(__file__).resolve().parent))[0] for s in e.get("sources") or []
             if s.get("reader") == "mshsl"}
    hosts = {h for _, h in NEARBY.values() if h}
    assert hosts <= set(names), hosts - set(names)
    assert len(names) == 12 and all(s.get("league_id") and s.get("team") for s in names.values()), names


def t_rec1():
    """The City's rec catalog, read 2026-10-24: each dated program once, at its next date."""
    src = {"url": "https://secure.rec1.com/MN/st-joseph-mn/catalog", "trust": "official"}
    *got, listed = rec1_items(json.loads(sample("rec1-catalog.json")), CITY, src, date(2026, 10, 24))
    got = {i["title"]: i for i in got}
    # Every program on its list, dated or not and full or not, so the writer knows one that left it (watch-every-place 49).
    assert listed["kind"] == "catalog" and {i["source_uid"] for i in got.values()} < set(listed["uids"]), listed
    group = json.loads(sample("rec1-catalog.json"))[0]
    off = lambda **kw: rec1_items([{**group, "sessions": [{**group["sessions"][0], **kw}]}], CITY, src, date(2026, 10, 24))
    assert not [i for i in off(canceled=True) if i["kind"] == "catalog"] and rec1_items([], CITY, src, date(2026, 10, 24)) == [], \
        "a list that read empty says nothing"
    assert sorted(got) == ["Chanhassen Dinner Theatre Day Trip", "Fall Craft Day", "Fall Puzzle Competition",
                           "Halloween Adult Dodgeball Tournament", "Winter Paint and Sip",
                           "Youth dodgeball", "Youth volleyball"], sorted(got)
    paint = got["Winter Paint and Sip"]
    assert (paint["start"], paint["end"], paint["place"]) == ("2026-12-11T19:00:00-06:00", "2026-12-11T21:00:00-06:00",
                                                             "Bad Habit Brewing Co"), paint
    assert (paint["blurb"], paint["price"]) == ("Sign up on the City's registration site.", "$50") and paint["source_uid"].startswith("rec1:")
    assert got["Youth volleyball"]["start"] == "2026-11-12T18:00:00-06:00", "a weekly run is read at its next Thursday"
    assert got["Fall Puzzle Competition"]["place"] == "", "Location TBD is no place"
    assert (got["Chanhassen Dinner Theatre Day Trip"]["blurb"], got["Chanhassen Dinner Theatre Day Trip"]["price"]) == \
        ("Sign up on the City's registration site.", "$91"), "a shared group text is left out; the fee is the price"
    # Only a fee of 0 says Free; a session with no price, or a null one, is unknown, and the page then shows none.
    paint_group = next(g for g in json.loads(sample("rec1-catalog.json")) if g["sessions"][0]["text"] == "Winter Paint and Sip")
    priced = lambda **price: rec1_items([{**paint_group, "sessions": [{**{k: v for k, v in paint_group["sessions"][0].items()
                                                                          if k != "price"}, **price}]}],
                                        CITY, src, date(2026, 10, 24))[0]["price"]
    assert (priced(price=0), priced(), priced(price=None), priced(price=12.5)) == ("Free", None, None, "$12.5")
    assert rec1_next("10/06-12/29", "Mon", date(2026, 12, 30)) is None and rec1_next("Open TBD", "", TODAY) is None
    assert rec1_next("12/28-01/04", "Sat", date(2026, 12, 29)) == date(2027, 1, 2), "a run over New Year"
    assert rec1_clock("9:30am") == (9, 30) and rec1_clock("12pm") == (12, 0) and rec1_clock("TBD") is None


def t_rec1_year_of_a_run():
    """A run's year is the first not over when its sign-ups opened (read 2026-11-23; BP app watch-every-place 48)."""
    opened, on = (lambda s: rec1_opened({"regStart": s})), date(2026, 11, 23)
    assert rec1_next("10/06-12/29", "Mon", on, opened=opened("09/22/2025")) is None, "last fall's Pilates, left in the catalog"
    assert rec1_next("11/12-12/10", "Thu", on, opened=opened("07/22/2026")) == date(2026, 11, 26), "this fall's volleyball"
    assert rec1_next("10/06-12/29", "Tue", on, opened=opened("10/20/2026")) == date(2026, 11, 24), "sign-ups opened after it began"
    assert rec1_next("01/11-03/01", "Mon", on, opened=opened("11/15/2026")) == date(2027, 1, 11), "this January's, in November"
    assert rec1_next("12/28-01/04", "Sat", on, opened=opened("11/01/2026")) == date(2027, 1, 2), "a run over New Year"
    assert rec1_next("12/28-01/04", "Sat", date(2026, 12, 31), opened=opened("12/30/2026")) == date(2027, 1, 2), "opened inside it"
    assert rec1_next("09/01-12/01", "Tue", date(2026, 2, 1), opened=opened("01/05/2026")) == date(2026, 9, 1), "opened 8 months before"
    assert rec1_next("02/29-03/28", "Mon", on, opened=opened("01/10/2030")) is None, "a leap day no year near it has"
    assert opened("") is None and rec1_opened({}) is None and rec1_next("11/12-12/10", "Thu", on) == date(2026, 11, 26), "no day: as before"


def t_rec1_skips_its_days():
    """Youth volleyball and dodgeball, Thursdays Nov 12 to Dec 10, leave out Thanksgiving in their details (read 2026-11-23);
    One details call a run, none for a one-day program or a run that is over (BP app watch-every-place 47)."""
    global fetch
    off, next_ = (lambda s: rec1_off({"Date Range": s})), (lambda off: rec1_next("11/12-12/10", "Thu", date(2026, 11, 23), off))
    assert off("11/12-12/10 (Excluding 11/26)") == [((11, 26), (11, 26))] and off("10/06-12/29") == []
    assert off("11/12-12/10 (Excluding 11/26, 12/3 & 12/10/26)") == [((11, 26),) * 2, ((12, 3),) * 2, ((12, 10),) * 2]
    assert off("12/17-01/14 (Excluding 12/24-12/31)") == [((12, 24), (12, 31))]
    for info in ({}, {"Location": "x"}, {"Date Range": ""}, {"Date Range": "Open"}, *({"Date Range": s} for s in (
            "11/12-12/10 (Excluding Thanksgiving)", "11/12-12/10 (Excluding )", "11/12-12/10 (except 11/26)", "11/12-12/10 (No session 11/26)")),
            *({"Date Range": "11/12-12/10", "Schedule Details": f"6p-7p every Thu  from Nov 12 to Dec 10 ({s}) at Kennedy"}
              for s in ("No class on Nov 26", "skips Nov 26"))):
        assert rec1_off(info) is None, f"an answer it doesn't know is never a plain weekday: {info}"
    assert next_([]) == date(2026, 11, 26) and next_(off("11/12-12/10 (Excluding 11/26)")) == date(2026, 12, 3)
    assert next_(off("11/12-12/10 (Excluding 11/26-12/3)")) == date(2026, 12, 10) and next_(off("11/12-12/10 (Excluding 11/26-12/10)")) is None
    assert rec1_next("12/17-01/14", "Thu", date(2026, 12, 20), off("12/17-01/14 (Excluding 12/24-1/7)")) == date(2027, 1, 14), "over New Year"
    catalog, details, asked = json.loads(sample("rec1-catalog.json")), json.loads(sample("rec1-details.json")), []

    def post(url, data=None, headers=None):
        what = url.split("/catalog/")[-1].split("/")
        if what[0] == "getSessionDetails":
            asked.append(what[-1])
            if what[-1] == broken:
                raise TimeoutError("slow")
            return None, json.dumps(details[what[-1]])
        got = {"getTabs": {"tabs": [{"id": 1, "label": "All Programs"}]},
               "getItems": {"hasMoreResults": False, "sections": [{"name": g["section"], "groups": [{"id": n, "type": "activity", "name": g["group"],
                                                                            "description": g["description"]}]}
                                         for n, g in enumerate(catalog)]}}.get(what[0])
        if what[0] == "getActivitySessions":
            got = {"items": catalog[int(what[-1])]["sessions"], "itemCount": len(catalog[int(what[-1])]["sessions"]) + more}
        return None, json.dumps(got) if got else '<body data-page-data="{&quot;checkoutData&quot;:{&quot;key&quot;:&quot;k&quot;}}">'
    real, broken, more, src = fetch, None, 0, {"url": "https://secure.rec1.com/MN/st-joseph-mn/catalog", "reader": "rec1"}
    day = lambda items: {i["title"]: i["start"][:10] for i in items if i["kind"] != "catalog"}
    read = lambda: read_all([{**CITY, "sources": [src]}], date(2026, 11, 23), {"rec1": read_rec1})
    fetch = post
    try:
        items, summary = read()
        assert day(items)["Youth volleyball"] == day(items)["Youth dodgeball"] == "2026-12-03", day(items)
        assert "Pilates Class" not in day(items) and sorted(asked) == ["4429084", "4429103"], asked
        assert summary[0]["error"] is None and summary[0]["items"] == len(items), summary
        assert [i["kind"] for i in items].count("catalog") == 1
        more = 1
        assert "catalog" not in [i["kind"] for i in read()[0]], "a list with a second page isn't whole: nothing has left it"
        broken, more = "4429084", 0
        items, summary = read()
        # Never the plain weekday (Thanksgiving) in its place: the program is out of this read, the others stay in.
        assert "Youth volleyball" not in day(items) and day(items)["Youth dodgeball"] == "2026-12-03", day(items)
        assert "Volleyball left out of this read" in summary[0]["error"] and summary[0]["items"] == len(items), summary
        broken, details["4429084"]["details"]["info"]["Date Range"] = None, "11/12-12/10 (Excluding Thanksgiving)"
        items, summary = read()
        assert "Youth volleyball" not in day(items) and "Volleyball left out" in summary[0]["error"], "words it can't read are the same"
        # A program missing from a morning's read is left as it was saved: no cancel, no move.
        from write_judged import plan, interest_ids
        saved = {"id": "e1", "status": "approved", "title": "Youth volleyball", "event_date": "2026-12-03", "start_time": "6 PM",
                 "all_day": False, "location": "Kennedy Community School", "source_name": CITY["_name"], "source_uid": "rec1:4429084",
                 "shows_from": "2026-11-19", "review_reason": None, "cancelled_at": None, "found": True, "category": None,
                 "mentions": [{"source_name": CITY["_name"], "source_uid": "rec1:4429084", "source_url": src["url"]}]}
        wrote = plan(items, [saved], date(2026, 11, 23), interest_ids())
        assert not wrote["cancelled"] and not wrote["closed"] and "e1" not in [g["id"] for g in wrote["events"]], wrote["cancelled"]
    finally:
        fetch = real


def t_part_file():
    """main in timed parts, on a fake clock: the first reads one source and says run again, with what it read in
    the part's file; the next reads only the other, then writes every item."""
    import contextlib, io, run, sys as system, tempfile
    global load, find_root
    clock = type("Clock", (), {"t": 1000.0, "monotonic": lambda self: self.t, "time": lambda self: self.t})()
    reads = []

    def slow(s, e, t):
        reads.append(s["url"])
        clock.t += 200
        return [{"kind": "news", "title": s["url"], "source_name": e["_name"]}, {"listing": {"day": TODAY}}]  # a date, as the league's
    entries = [{"_name": n, "_town": "st-joseph-mn", "status": "active", "sources": [{"url": f"https://{n}", "reader": "slow"}]}
               for n in ("a", "b")]
    saved = load, find_root, system.argv, run.time
    READERS["slow"] = slow
    try:
        with tempfile.TemporaryDirectory() as tmp:
            part, got = Path(tmp) / "part.json", Path(tmp) / "items.jsonl"
            load, find_root, run.time = (lambda root: (entries, [])), (lambda *a: Path(tmp)), clock
            system.argv = ["read_events.py", "--part", str(part), "--items", str(got), "--minutes", "1", "--today", "2026-11-03"]
            said = [io.StringIO(), io.StringIO()]
            with contextlib.redirect_stdout(said[0]):
                main()
            kept, written = json.loads(part.read_text()), got.exists()
            with contextlib.redirect_stdout(said[1]):
                main()
            items = [json.loads(ln)["title"] for ln in got.read_text().splitlines()]
    finally:
        load, find_root, system.argv, run.time = saved
        del READERS["slow"]
    assert said[0].getvalue() == "[read] run again: 1 of 2 sources read\n" and not written, said[0].getvalue()
    assert list(kept["sources"]) == ["a|https://a"] and "robots" in kept["state"], kept
    assert reads == ["https://a", "https://b"] and items == ["https://a", "https://b"], (reads, items)


def t_read_through_firecrawl():
    """BP app watch-every-place 70: read on Monday and Thursday, the copy serves the days between, a read that failed is
    a failing source and is tried again the next day."""
    page, asked = sample("kennedy-calendar.html"), []

    class Store:
        files = {}

        def storage_overwrite(self, path, data, kind):
            self.files[path] = data

        def storage_get(self, path):
            if path not in self.files:
                raise DbError("GET", path, 400, '{"statusCode":"404","error":"not_found","message":"Object not found"}')
            return self.files[path]

    def scrape(url, fmt, plain):
        assert fmt == "rawHtml" and plain, (fmt, plain)
        asked.append(url)
        return page

    def refused(*_, **__):
        raise RuntimeError("Firecrawl read nothing (HTTP 403)")
    db, src = Store(), {"url": "https://k/calendar", "reader": "finalsite-calendar", "read_from": "firecrawl"}
    school = {"id": "kennedy", "_name": "Kennedy Community School"}
    thu = date(2026, 10, 15)
    day = lambda n, get=scrape: from_firecrawl(src, school, thu + timedelta(n), db, get)
    first = day(0)
    assert first and len(asked) == 2 and first == read_finalsite_calendar(src, school, thu, lambda u, **_: (200, page)), asked
    assert day(0, refused) == first, "the same day is read once"
    for n in (1, 2, 3):  # Friday to Sunday
        assert day(n, refused) == still_ahead(first, thu + timedelta(n)), n
    for n in (4, 5):  # Monday refused, so Tuesday asks again: Thursday's copy is too old
        try:
            day(n, refused)
            raise AssertionError(f"day {n} was not asked")
        except RuntimeError as ex:
            assert "403" in str(ex), ex
    assert day(5) and len(asked) == 4 and day(6, refused) is not None, asked

    class Down(Store):
        def storage_get(self, path):
            raise DbError("GET", path, 500, "down")
    try:
        from_firecrawl(src, school, thu, Down(), scrape)
        raise AssertionError("Storage down read as no copy")
    except DbError:
        assert len(asked) == 4, asked


def t_failure_in_summary():
    def boom(*_):
        raise TimeoutError("the site took too long")
    entry = {"_name": "Somewhere", "sources": [{"url": "https://a", "reader": "boom"}, {"url": "https://b", "reader": "fine"},
                                               {"url": "https://c", "kind": "website", "method": "fetch"}]}
    items, summary = read_all([entry], TODAY, {"boom": boom, "fine": lambda s, e, t: [{"title": "x"}]})
    assert items == [{"title": "x"}] and len(summary) == 2, (items, summary)
    assert "TimeoutError" in summary[0]["error"] and summary[1] == dict(summary[1], items=1, error=None), summary


def t_items_fit_the_writer():
    from write_judged import plan, interest_ids
    entry = {"_name": "Kennedy Community School"}
    items = (pathify_items(json.loads(sample("csbsju-events.json")), entry, {"url": "https://my.csbsju.edu/api"}, TODAY)
             + road_items(json.loads(sample("511-features.json"))["features"], entry, {}, box(45.5647, -94.3183, 30))
             + finalsite_calendar_items(sample("kennedy-calendar.html"), "u", entry, {}, TODAY)
             + finalsite_news_items(sample("kennedy-news.html"), "u", entry, {})
             + hcms_items(json.loads(sample("stearns-news.json")), json.loads(sample("stearns-events.json")),
                          {"_name": "Stearns County"}, {"token_page": "u"}, TODAY, TOWNS["st-joseph-mn"])
             + games(league_sample(), LEAGUE_DAY)[0]
             + diocese_items(sample("diocese-calendar.ics"), entry, {"url": "u", "trust": "squishy"}, TODAY))
    r = plan(items, [], TODAY, interest_ids())
    bad = [(i["title"], o) for i, o in zip(items, r["outcomes"]) if o[0] == "skipped"]
    # "kept apart" and "place not in the registry" are reports for Jesse, not failures.
    assert not bad and not [n for n in r["notes"] if "kept apart" not in n and "not in the registry" not in n], (bad, r["notes"])
    rows = {g["row"]["title"]: g["row"] for g in r["events"]}
    assert rows["SJU Football vs Concordia: Homecoming"]["location"] == "Clemens Stadium, Collegeville"
    assert rows["Fix-It Clinic"]["location"] == "Clemens Library", "St. Joseph needs no town on its place line"
    assert rows["Christmas Craft Sale at Saint Scholastica Convent"]["location"] == "Saint Scholastica Convent, St. Cloud"
    assert rows["Tech Girls Swim vs Sartell"]["location"] == "St. Cloud Tech High School", "the venue already names its town"
    assert rows["Sartell Girls Soccer vs St. Cloud"]["category"] == "watch_sports"
    lines = {(g["row"]["title"], g["row"]["location"]) for g in r["events"] if g["row"]["source_name"] in (
        "St. Anne’s Christian Women of Luxemburg", "Knights of Columbus", "Church of St. Boniface", "Catholic Charities")}
    assert lines == {("Breakfast", "St. Wendelin Parish, Luxemburg"), ("Breakfast", "St. Joseph Parish"),
                     ("Christmas Concert", "St. Boniface Parish, Cold Spring"),
                     ("Toys for Tots Collection", "Catholic Charities – Emergency Services, St. Cloud")}, lines
    knights = next(g["row"] for g in r["events"] if g["row"]["source_name"] == "Knights of Columbus")
    assert knights["place_entry_id"] == "church-jospehs-st", "the paper's St. Joseph Parish is the Church of Saint Joseph"


def t_sidearm():
    """SIDEARM's feeds (sourcing-costs 04): a home game as the portal writes it, an away game with the host first for
    followers, a game on far neutral ground for followers, near neutral ground for everyone; a played game, a playoff
    with no opponent or place yet and the dance team out."""
    day = date(2026, 11, 30)
    read = lambda h: {i["title"]: i for i in sidearm_items(sample(f"sidearm-{h}.ics"), {"_name": h},
                                                           {"url": f"https://{h}.com/calendar.ashx/calendar.ics"}, day)
                      if i["kind"] == "event"}
    sju, csb = read("gojohnnies"), read("gobennies")
    assert sorted(sju) == ["SJU Basketball vs Hamline", "SJU Basketball vs Trine", "SJU Football vs DePauw: NCAA Third Round",
                           "St. Scholastica Hockey vs SJU"], sorted(sju)
    home = sju["SJU Basketball vs Hamline"]
    assert (home["source_name"], home["start"][:16], home["followers_only"], home["area"], home["town"], "game" in home,
            home["blurb"], home["source_uid"]) == ("SJU Athletics", "2026-12-02T19:00", False, "campus", "Collegeville",
                                                   False, "Basketball: Saint John's hosts Hamline.",
                                                   "sidearm:vcal_9434-gojohnnies.com"), home
    assert home["source_url"].startswith("https://tickets.csbsju.edu/"), "its ticket page, as the portal's"
    away = sju["St. Scholastica Hockey vs SJU"]
    assert (away["game"]["teams"], away["followers_only"], away["activity_team"], away["town"]) == (
        ["St. Scholastica", "Saint John's"], True, "saint-johns", None), away
    assert away["game"]["sport"] == "Hockey", "the feed's \"#15 Hockey\" is a ranking: live scores follow \"Hockey\""
    trine = sju["SJU Basketball vs Trine"]
    assert (trine["game"]["teams"], trine["followers_only"], trine["blurb"]) == (
        ["Saint John's", "Trine"], True, "Basketball: Saint John's and Trine play."), "Stevens Point, Wis. is far"
    assert set(csb) == {"CSB Basketball vs Bethel: Alumnae Day", "CSB Softball vs UW-Stout",
                        "CSB Swim and Dive vs Rochester Invite"}, sorted(csb)
    assert not csb["CSB Softball vs UW-Stout"]["followers_only"], "St. Cloud's Husky Dome is near: everyone's"
    # Town data loop 480: a team's NCAA final before it qualifies (Mar 20) waits, though "Championship" names a meet.
    dec20 = [i["title"] for i in sidearm_items(sample("sidearm-gobennies.ics"), {"_name": "gobennies"},
                                               {"url": "https://gobennies.com/calendar.ashx/calendar.ics"}, date(2026, 12, 20))
             if i["kind"] == "event"]
    assert "CSB Basketball vs NCAA Division III National Championship" not in dec20, "a playoff with no opponent yet"
    assert csb["CSB Basketball vs Bethel: Alumnae Day"]["blurb"].endswith("Alumnae Day."), "its night"
    assert sidearm_items("BEGIN:VCALENDAR\nEND:VCALENDAR", {"_name": "x"}, {"url": "https://gobennies.com/x"}, day) == [], \
        "an empty feed calls nothing off"
    played = sidearm_results(sample("sidearm-gojohnnies.ics"), date(2026, 11, 1))
    assert played == {"sidearm:vcal_9555-gojohnnies.com": (4, 2, None)}, played  # Oct 30, "W 4-2"; the rest still to play
    result = lambda said: sidearm_results("BEGIN:VCALENDAR\nBEGIN:VEVENT\nUID:g\nDTSTART:20261205T010000Z\nSUMMARY:x\n"  # noqa: E731
                                          f"DESCRIPTION:x\\n{said}\\nTickets: x\nEND:VEVENT\nEND:VCALENDAR", date(2026, 12, 5))["sidearm:g"]
    assert result("T 1-1 (OT; SJU, 1-0)") == (1, 1, ("SJU", 1, 0)), "SJU vs St. Scholastica, Dec 4, as the feed has it"
    assert result("T 2-2 (St. Olaf, 3-1)") == (2, 2, ("St. Olaf", 3, 1)), "no OT word, the other team's"
    assert [result(s)[2] for s in ("T 1-1 (OT)", "T 1-1", "W 2-1 (OT; SJU, 1-0)", "T 1-1 (OT; SJU, 1-1)", "T 1-1 (OT, 1-0)",
                                          "T 1-1 (4-3-3, 1-0-2 MIAC)")] == [None] * 6, "a plain tie, a win, a level count, a record"
    assert sidearm_results(sample("sidearm-gojohnnies.ics"), date(2026, 11, 5)) == {}, "older than 3 days: left alone"
    meet = csb["CSB Swim and Dive vs Rochester Invite"]
    assert meet["followers_only"] and meet["all_day"] and "game" not in meet and meet["blurb"] is None, "a meet away"
    # A dual in a meet's sport on neutral ground, Jan 8 2027: SJU hosts nobody in Plymouth, Wis. (BP app backlog 177).
    dual = lambda place: sidearm_items("BEGIN:VCALENDAR\nBEGIN:VEVENT\nUID:d\nDTSTART:20270108T213000Z\n"  # noqa: E731
                                       "SUMMARY:Saint John's University Wrestling vs UW-Platteville\n"
                                       f"LOCATION:{place}\nEND:VEVENT\nEND:VCALENDAR", {"_name": "gojohnnies"},
                                       {"url": "https://gojohnnies.com/calendar.ashx/calendar.ics"}, date(2027, 1, 1))[0]
    assert [(d["title"], d["blurb"]) for d in map(dual, ("Plymouth\\, Wis.", "Collegeville\\, Minn., Sexton Arena"))] == [
        ("SJU Wrestling vs UW-Platteville", "Wrestling: Saint John's and UW-Platteville play."),
        ("SJU Wrestling vs UW-Platteville", "Wrestling: Saint John's hosts UW-Platteville.")], "who hosts a dual"
    # A meet over days: SIDEARM's DTEND is its last day's start, Mar 13 10 AM, not its end (BP app data-audit 2027-01
    # APP-06, town data loop 1168). The last day alone goes on, and the writer ends it at midnight after it.
    span = lambda start, end: sidearm_items("BEGIN:VCALENDAR\nBEGIN:VEVENT\nUID:m\n"  # noqa: E731
                                            f"DTSTART:{start}\nDTEND:{end}\n"
                                            "SUMMARY:Saint John's University Wrestling at NCAA III Championships\n"
                                            "LOCATION:Cedar Rapids\\, Iowa\nEND:VEVENT\nEND:VCALENDAR", {"_name": "gojohnnies"},
                                            {"url": "https://gojohnnies.com/calendar.ashx/calendar.ics"}, date(2027, 1, 1))[0]["end"]
    assert span("20270312T160000Z", "20270313T160000Z") == "2027-03-13", "two days of a meet: its last day"
    assert span("20270109T033000Z", "20270109T063000Z") == "2027-01-09T00:30:00-06:00", "a night game past midnight keeps its end"
    assert span("20270109T010000Z", "20270109T030000Z") == "2027-01-08T21:00:00-06:00", "one evening keeps its end"

def t_game_ticket_prices():
    """A game's ticket price from the site that sells it (BP app watch-every-place 51): the colleges' portal gives each
    home game's lowest ("From $7") and its own page; Tix.com its list's lowest and highest; nothing when none is given."""
    day = date(2026, 11, 30)
    portal = portal_listings(sample("csbsju-tickets.html"), day)
    # The season pass has no game's day box and is left out.
    assert [(l["day"], l["price"]) for l in portal] == [(date(2026, 12, 5), "From $7"), (date(2026, 12, 10), None),
                                                       (date(2026, 12, 2), "From $7")], portal
    read = {i["title"]: i for i in sidearm_items(sample("sidearm-gojohnnies.ics"), {"_name": "SJU Athletics"},
                                                  {"url": "https://gojohnnies.com/calendar.ashx/calendar.ics"}, day, portal)
            if i["kind"] == "event"}
    home = read["SJU Basketball vs Hamline"]
    assert (home["price"], home["source_url"]) == ("From $7", "https://tickets.csbsju.edu/event/sju-basketball-vs-hamline-ab12cd"), home
    assert "price" not in read["St. Scholastica Hockey vs SJU"], "an away game: the portal sells only home games"
    hockey = next(l for l in portal if "hockey" in l["words"])
    assert portal_game(portal, "https://tickets.csbsju.edu/section/x", date(2026, 12, 10), "Hockey", "St. Olaf") is hockey
    assert portal_game(portal, hockey["url"], date(2027, 1, 1), "Football", "x") is hockey, "its own page, whatever the day"
    assert portal_game(portal, "https://tickets.csbsju.edu/section/x", date(2026, 12, 5), "Hockey", "St. Olaf") is None, \
        "another day: none"
    assert portal_game([], "u", day, "Basketball", "Hamline") is None
    t = lambda lo, hi, hide=False: tix_price({"MinPrice": lo, "MaxPrice": hi, "SuppressPrices": hide})
    assert (t(10.0, 10.0), t(0.0, 10.0), t(1.0, 11.5), t(0, 0), t(5, 10, True), t(None, 10), t(10, 5)) == \
        ("$10", "Free to $10", "From $1", "Free", None, None, None)
    assert (money(7.0), money(1250), money(0.5)) == ("$7", "$1,250", "$0.50")


def t_rec1_signup_by():
    """The last day to sign up, from the catalog's "Registration: Nov 2-Dec 3" line (watch-every-place 51)."""
    by = lambda line, day: rec1_signup_by({"basicInfo": [line, "Dates: Dec 10"]}, day)
    assert by("Registration: Nov 2-Dec 3", date(2026, 12, 10)) == "2026-12-03"
    assert by("Registration: Dec 1-3", date(2026, 12, 10)) == "2026-12-03", "one month named once"
    assert by("Registration: Dec 1-Jan 5", date(2027, 1, 9)) == "2027-01-05", "over New Year"
    assert by("Registration: Nov 20-Dec 20", date(2027, 1, 4)) == "2026-12-20", "a January class whose sign-ups end in December"
    assert by("Registration: Nov 2-Dec 20", date(2026, 12, 8)) == "2026-12-20", "sign-ups still open once the class starts"
    assert by("Dates: Dec 10", date(2026, 12, 10)) is None and rec1_signup_by({}, date(2026, 12, 10)) is None
    assert by("Registration: Foo 1-Bar 3", date(2026, 12, 10)) is None, "a month it can't read: none"
    src = {"url": "https://secure.rec1.com/MN/st-joseph-mn/catalog", "trust": "official"}
    group = next(g for g in json.loads(sample("rec1-catalog.json")) if g["sessions"][0]["text"] == "Winter Paint and Sip")
    item = rec1_items([{**group, "sessions": [{**group["sessions"][0], "basicInfo": ["Registration: Nov 2-Dec 3"]}]}],
                      CITY, src, date(2026, 10, 24))[0]
    assert item["signup_by"] == "2026-12-03", item
    assert rec1_items([group], CITY, src, date(2026, 10, 24))[0]["signup_by"] is None, "no line: no date"


def t_gobound():
    def ev(uid, summary, key="", level="", name="", geo="45.570271;-94.210471", status="CONFIRMED",
           start="20261120T190000", place="St. Cloud Apollo High School Performing Arts Center"):
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:{start}\r\nGEO:{geo}\r\nLOCATION:{place}\r\n"
                f"STATUS:{status}\r\nSUMMARY:{summary}\r\nUID:{uid}\r\nURL:https://gobound.com/direct/comps/{uid}/show\r\n"
                f"X-BND-ACTIVITYKEY:{key}\r\nX-BND-ACTIVITYLEVEL:{level}\r\nX-BND-ACTIVITYNAME:{name}\r\nEND:VEVENT\r\n")
    ics = "".join([
        ev("a1", "Drama: Apollo Theater Presents: The SpongeBob Musical (Varsity)", "theatre", "Varsity", "Drama"),
        ev("a2", "Volleyball\\, Girls: Brainerd vs St. Cloud Apollo (Varsity)", "volleyball", "Varsity", "Volleyball\\, Girls"),
        ev("a3", "Apollo Boys Soccer Season Pass", "soccer", "", "Soccer\\, Boys"),
        ev("a4", "Choir: Apollo Choir Concert (Varsity)", "choir", "Varsity", "Choir", status="CANCELLED"),
        ev("a5", "Band: Detroit Lakes Band Festival (Varsity)", "band", "Varsity", "Band", geo="46.808275;-95.837446"),
        ev("a6", "Choir:  vs  (Fall Show)", "choir", "Fall Show", "Choir"),
        ev("a7", "Choir:  vs  (High School Choir)", "choir", "High School Choir", "Choir"),
        ev("a8", "Fall Play", start="20261029T190000"),
        ev("a9", "Prom", start="20270501T190000"),
        ev("a10", 'SRRHS Fall Musical\\, "Disney\\, The Little Mermaid"', start="20261112T190000"),
        ev("k1", "Soccer\\, Boys: Melrose Area vs Kennedy Community MS (Middle School)", "soccer", "Middle School",
           "Soccer\\, Boys", place="Kennedy Community School Kennedy Field"),
        ev("k2", "Volleyball\\, Girls: TBD vs Kennedy Community MS (Middle School)", "volleyball", "Middle School",
           "Volleyball\\, Girls"),
        ev("k3", "Basketball\\, Girls: Holdingford vs Kennedy Community MS (Middle Sc", "basketball", "Middle School",
           "Basketball\\, Girls", place="Kennedy Community School Kennedy Field"),
        ev("a11", "Volleyball\\, Girls: Brainerd vs St. Cloud Apollo (Junior Varsity)", "volleyball", "Junior Varsity",
           "Volleyball\\, Girls"),
        ev("a12", "Volleyball\\, Girls: St. Cloud Apollo vs Fergus Falls (Varsity)", "volleyball", "Varsity",
           "Volleyball\\, Girls", geo="46.283016;-96.077558", place="Fergus Falls High School Gold Gym"),
        ev("a13", "Volleyball\\, Girls: Volleyball Banquet (Varsity)", "volleyball", "Varsity", "Volleyball\\, Girls"),
        # Real ones from the first dry run (2026-10-26): no activity, a banquet a show word matched,
        # an empty name, a meet named only "Competition".
        ev("a14", "No School"), ev("a15", "Boys Soccer Banquet - Play Soccer"),
        ev("a16", "Wrestling:", "wrestling", "", "Wrestling"),
        ev("a17", "Robotics: Competition", "robotics", "", "Robotics"),
        # A meet sport's event posted with only who goes (Sartell's "Girls Varsity" wrestling, Dec 18-19), and a
        # team sport's, a game with no opponent yet.
        ev("a18", "Wrestling:  vs  (Girls Varsity)", "wrestling", "Girls Varsity", "Wrestling", place=""),
        ev("a19", "Wrestling:", "wrestling", "Boys MS", "Wrestling"),
        ev("a20", "Basketball\\, Girls:  vs  (Girls Varsity)", "basketball", "Girls Varsity", "Basketball\\, Girls"),
        ev("a21", "Hockey\\, Boys: River Lakes vs  (Varsity)", "hockey", "Varsity", "Boys Hockey", geo="46.867588;-96.880953"),
        ev("a22", "Art Club"),
    ])
    src = {"url": "https://www.gobound.com/mn/schools/stcloudapollo/calendar/ical", "trust": "official"}
    got = bound_items(ics, {"_name": "Apollo High School"}, src, date(2026, 10, 25))
    events = [i for i in got if i["kind"] == "event"]
    # Everyone's: the plays and concerts within 20 miles. Followers only: the band festival 170 miles off, a middle school
    # game that isn't Apollo's level, the JV game, the varsity game away, the banquet, a club (school-activities 03). The varsity game at home
    # stays the league's; the season pass and the cancelled concert stay out.
    assert [(i["title"], i["followers_only"]) for i in events] == [
        ("The SpongeBob Musical", False), ("Detroit Lakes Band Festival", True),
        ("Fall Show", False), ("Fall Play", False), ("The Little Mermaid", False),
        ("Kennedy Boys Soccer vs Melrose · MS", True), ("Kennedy Girls Basketball vs Holdingford · MS", True),
        ("Apollo Volleyball vs Brainerd · JV", True), ("Fergus Falls Volleyball vs Apollo", True),
        ("Volleyball Banquet", True), ("Boys Soccer Banquet - Play Soccer", True),
        ("Robotics Competition", False), ("Apollo Girls Wrestling Meet", True),
        ("Apollo Boys Wrestling Meet · MS", True), ("Art Club", True)], events
    assert [(i["activity_team"], i["activity_name"]) for i in events[:2]] == [("apollo", "Drama"), ("apollo", "Band")]
    # Bound's own activity first, else the one its title names: Sauk Rapids-Rice's musical, a club (school-search 07).
    named = {i["title"]: i["activity_name"] for i in events}
    assert (named["The Little Mermaid"], named["Art Club"], named["Fall Play"]) == ("Musical", "Art Club", None), named
    assert events[8]["area"] == "announced", "an away game isn't the writer's 20-mile game"
    assert got[0]["source_uid"] == "bound:a1" and got[0]["start"] == "2026-11-20T19:00:00-06:00"
    assert got[-1] == {"kind": "schedule", "uid_prefix": "bound:", "from": "2026-10-25", "through": "2027-01-23",
                       "sources": ["Apollo High School"]}, "the schedule line: a dropped event was called off"
    # Lines read from the seven schools' calendars on 2026-11-04.
    def one(summary, key, level, name, place="Sartell High School Gym"):
        got = bound_items(ev("r1", summary, key, level, name, place=place), {"_name": "Sartell High School"}, src,
                          date(2026, 10, 25))
        return got[0] if got else None
    for summary, name, level, want in [
            ("Nordic Ski Racing\\, Boys: Section Championship (Varsity)", "Nordic Ski Racing\\, Boys", "Varsity",
             "Section Nordic Skiing Championship"),
            ("Wrestling: Pierz Tri (Varsity)", "Wrestling", "Varsity", "Pierz Wrestling Tri"),
            ("Dance: Best of the Best (Varsity)", "Dance", "Varsity", "Best of the Best Dance"),
            ("Swimming and Diving\\, Boys: StormHawk Invitational 2026 (Varsity)", "Swimming and Diving\\, Boys", "Varsity",
             "StormHawk Swim Invitational 2026"),
            ("Girls Nordic Ski: Central Lakes Nordic Championship (Varsity)", "Girls Nordic Ski", "Varsity",
             "Central Lakes Nordic Championship"),
            ("Dance: Conference Kick (Varsity)", "Dance", "Varsity", "Conference Kick"),
            ("Dance: Edina Invite (Varsity) (Time TBA)", "Dance", "Varsity", "Edina Dance Invite"),
            # Two levels of one meet say which (2026-11-05, ROCORI's and Sartell's calendars).
            ("Dance: Albany Dance Invitational (Junior Varsity)", "Dance", "Junior Varsity", "Albany Dance Invitational · JV"),
            ("Competitive Dance: Albany Dance Invitational (Varsity)", "Competitive Dance", "Varsity",
             "Albany Dance Invitational"),
            ("Wrestling: Mora Invitational (Girls Varsity)", "Wrestling", "Girls Varsity", "Mora Wrestling Invitational · Girls"),
            ("Wrestling: Girls Sectional (Girls JV)", "Wrestling", "Girls JV", "Girls Sectional Wrestling · JV"),
            ("Wrestling: Defender Invite (Middle School)", "Wrestling", "Middle School", "Defender Wrestling Invite · MS"),
            ("Dance: Conference Kick (High Kick JV)", "Dance", "High Kick JV", "Conference Kick · JV"),
            ("Dance: Conference Kick (High Kick V)", "Dance", "High Kick V", "Conference Kick"),
            ("Dance: Junior Varsity Jazz Dance (Jazz JV)", "Dance", "Jazz JV", "Junior Varsity Jazz Dance"),
            ("Wrestling: Wrestling Invitational (Girls JH)", "Wrestling", "Girls JH", "Wrestling Invitational"),
            # A meeting for all spring sports, filed under one of them, keeps its own name (Sartell, Mar 15 2027:
            # it read "SMS Spring Sports Parent / Athlete Track & Field Meeting"; BP app ledger 147).
            ("SMS Spring Sports Parent / Athlete Meeting", "Track & Field\\, Girls", "",
             "SMS Spring Sports Parent / Athlete Meeting")]:
        assert one(summary, name.split("\\")[0].split()[0].lower(), level, name)["title"] == want, summary
    kb = one("Knowledge Bowl: North Branch vs Sartell (Varsity)", "knowledgebowl", "Varsity", "Knowledge Bowl")
    assert (kb["title"], kb["interest"], "game" in kb) == ("Sartell Knowledge Bowl vs North Branch", None, False), kb
    # Bound shows a level in brackets with its level field empty: "Competition: Robotics" (watch-every-place 53).
    robot = bound_items(ev("r2", "Robotics: Competition (Robotics) (Time TBA)", "robotics", "", "Robotics").replace(
        "SUMMARY:", "DESCRIPTION:Robotics Robotics - Competition\r\nSUMMARY:"), {"_name": "Cathedral High School"}, src,
        date(2026, 10, 25))
    assert robot[0]["title"] == "Robotics Competition", robot[0]["title"]
    # The same with no name at all: Cathedral's musical, Feb 25-27, was skipped; a meet lost "(C Team)" (62).
    empty = lambda uid, summary, key, act, words: bound_items(ev(uid, summary, key, "", act).replace(
        "SUMMARY:", f"DESCRIPTION:{words}\r\nSUMMARY:"), {"_name": "St. Cloud Cathedral High School"}, src, date(2026, 10, 25))
    show = empty("m9", "Theatre:  vs  (Musical)", "theatre", "Theatre", "Musical Theatre -  vs")
    assert [i["title"] for i in show if "title" in i] == ["Cathedral Musical"], show
    quad = empty("q9", "Wrestling: Sauk Rapids-Rice\\, Zimmerman\\, & Milaca Quad (C Team)", "wrestling", "Wrestling",
                 "C Team Wrestling - Sauk Rapids-Rice\\, Zimmerman\\, & Milaca Quad")
    assert quad[0]["title"] == "Sauk Rapids-Rice, Zimmerman, & Milaca Wrestling Quad · C-squad", quad[0]["title"]
    game = one("Basketball\\, Boys: Osseo vs St. Cloud Tech (B) (Time TBA)", "basketball", "B", "Basketball\\, Boys")
    assert game["game"]["teams"][0] == "Tech" and "TBA" not in game["title"], game["title"]
    assert one("Nordic Ski Racing\\, Girls: (JV) (Time TBA)", "nordic", "JV", "Nordic Ski Racing\\, Girls") is None, \
        "no name and no time: nothing to show"
    assert one("Theatre: vs St. Cloud Cathedral (Winter Show)", "theatre", "Winter Show", "Theatre")["title"] == "Winter Show", \
        "a show has no opponent: its level names it"
    for raw, want in [("ROCORI High School High School Gym North Court #3", "ROCORI High School Gym North Court #3"),
                      ("St. Cloud Tech High School Gym Gym-West Court", "St. Cloud Tech High School Gym-West Court"),
                      ("Foley High School Foley High School Main Gym", "Foley High School Main Gym"),
                      ("Foley Intermediate School Foley Field House Field House - Court 1",
                       "Foley Intermediate School Foley Field House - Court 1"),
                      ("Long Prairie-Grey Eagle High School High School: Main Gym",
                       "Long Prairie-Grey Eagle High School: Main Gym"),
                      ("Paynesville Area High School Middle School Gym", "Paynesville Area High School Middle School Gym")]:
        got = one("Wrestling: Pierz Tri (Varsity)", "wrestling", "Varsity", "Wrestling", place=raw)
        assert got["place"] == want, got["place"]
    about = one("Basketball\\, Boys: Osseo vs St. Cloud Tech (B)", "basketball", "B", "Basketball\\, Boys",
                place="ROCORI High School High School Gym")["blurb"]
    assert "High School High School" not in about, about
    for empty in ("BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n", ev("p1", "Apollo Boys Soccer Season Pass", "soccer")):
        assert bound_items(empty, {"_name": "Apollo High School"}, src, date(2026, 10, 25)) == [], \
            "a schedule with nothing on it calls nothing off"
    kennedy = bound_items(ics, {"_name": "Kennedy Community School"}, {**src, "game_levels": ["Middle School"]},
                          date(2026, 10, 25))
    game = [i for i in kennedy if "game" in i]
    # The home team first, as the league's (Bound names the visitors first).
    assert [(i["title"], i["game"], i["followers_only"], i["blurb"]) for i in game if "Melrose" in i["title"]] == [
        ("Kennedy Boys Soccer vs Melrose · MS", {"sport": "Boys Soccer · MS", "teams": ["Kennedy", "Melrose"]}, False,
         "Middle school boys soccer: Kennedy hosts Melrose.")], game
    assert "Kennedy Girls Basketball vs Holdingford · MS" in [i["title"] for i in game], \
        "a title Bound cut off loses its stub"
    # A game's sport says its level, and only a level; a name keeps none of Bound's brackets (game-card 16).
    tech = one("Basketball\\, Boys: St. Cloud Tech (Junior Varsity) (Time TBA) vs Osseo (Junior Varsity)", "basketball",
               "Junior Varsity", "Basketball\\, Boys")
    assert tech["game"] == {"sport": "Boys Basketball · JV", "teams": ["Osseo", "Tech"]}, tech["game"]
    assert tech["title"] == "Osseo Boys Basketball vs Tech · JV" and "(Time TBA)" not in tech["blurb"], tech
    for name, level, want in (("Adapted Floor Hockey", "CI", "Adapted Floor Hockey"),
                              ("MS Coed Wrestling", "Middle School", "MS Coed Wrestling")):
        got = one(f"{name}: Moorhead vs St. Cloud ({level})", "x", level, name)
        assert got["game"]["sport"] == want and level.split()[0] in got["title"] + got["blurb"], got
    away = next(i for i in events if "Fergus" in i["title"])
    assert away["game"]["sport"] == "Volleyball", "varsity says no level"
    assert (away["game"]["teams"], away["blurb"]) == (["Fergus Falls", "Apollo"], "Varsity volleyball: Fergus Falls "
                                                      "hosts Apollo."), away
    from write_judged import tidy_title as _tidy
    # A middle school's show or meet says so, as its games do: the title is all the tagger reads (watch-every-place 53).
    for summary, key, level, words, want in [
            ("Choir: Christmas Choir Concert (doors open at 5:45pm) (Middle School Choir)", "choir", "Middle School Choir",
             "Middle School Choir Choir - Christmas Choir Concert (doors open at 5:45pm)", "Christmas Choir Concert · MS"),
            ("Robotics: Tech Robotics Meet (Middle School)", "robotics", "", "Middle School Robotics - Tech Robotics Meet",
             "Tech Robotics Meet · MS"),
            ("Choir: Christmas Concert (High School Choir)", "choir", "High School Choir",
             "High School Choir Choir - Christmas Concert", "Christmas Concert")]:
        item = bound_items(ev("m1", summary, key, level, key.title()).replace("DTSTART", f"DESCRIPTION:{words}\r\nDTSTART", 1),
                           {"_name": "Cathedral High School"}, src, date(2026, 10, 25))[0]
        assert _tidy(item["title"]) == want, (summary, item["title"])
    assert bound_team({"_name": "Kennedy Community School"}) == "kennedy"
    assert bound_team({"_name": "Sauk Rapids-Rice High School"}) == "sauk-rapids-rice"
    # One Event for a festival every school lists, posted by the school whose venue it is.
    jazz = ev("j1", "Jazzband: Central Lakes Jazz Festival (Varsity)", "jazzband", "Varsity", "Jazz Band",
              place="St. Cloud Tech High School Performing Arts Center")
    both = [i for s in ("Apollo High School", "Tech High School")
            for i in bound_items(jazz, {"_name": s}, src, date(2026, 10, 25)) if i["kind"] == "event"]
    assert [i["source_name"] for i in one_each(both)] == ["Tech High School"]
    assert "same" not in one_each(both)[0], "the merge key never reaches the writer"
    assert "joined" not in one_each(both)[0], "one id on two schools is one Event, nothing to keep beside it"
    meet = lambda uid, name: bound_items(ev(uid, f"High Kick V Dance: {name} (High Kick V)", "dance", "High Kick V", "Dance",
                                            place="St. Cloud Cathedral High School"), {"_name": "Cathedral High School"}, src,
                                         date(2026, 10, 25))
    one = one_each(meet("k1", "Conference Kick") + meet("k2", "Granite Ridge"))
    assert [(i["source_uid"], [j["source_uid"] for j in i.get("joined", ())]) for i in one if i["kind"] == "event"] == [("bound:k2", ["bound:k1"])], \
        f"one meet under two ids: the copy not kept rides along for the writer: {one}"



def t_league_stops_past_the_part():
    """A league that hangs on every call: once the part is 150 s past its end the school's next
    call isn't made, nothing of the school is saved, and the next part reads it whole, so no part
    passes the cloud's 10 minutes."""
    import run
    global fetch
    clock, made = type("Clock", (), {"t": 0.0, "monotonic": lambda self: self.t})(), []

    def hanging(url, timeout=None):
        made.append(url)
        clock.t += 117  # a hanging call with fetch's own retry
        raise TimeoutError("timed out")

    def school(s, e, t):
        league_fetch(s["url"], wait=lambda pause: setattr(clock, "t", clock.t + pause))
        return []
    entries = [{"_name": "Tech High School", "sources": [{"url": "mshsl:Tech", "reader": "mshsl", "trust": "official"}]}]
    was = run.time, fetch
    try:
        run.time, fetch, saved = clock, hanging, {}
        read_all(entries, LEAGUE_DAY, {"mshsl": school}, saved, deadline(2))
        cut = (len(made), clock.t, dict(saved))
        fetch = lambda url, timeout=None: (200, "page")
        read_all(entries, LEAGUE_DAY, {"mshsl": school}, saved, deadline(2))
    finally:
        run.time, fetch = was
    assert cut[2] == {} and cut[0] == 3, f"the school is left for the next part after 3 calls: {cut}"
    assert cut[1] <= 120 + 150 + 117 + 20, f"the part's league calls end in time: {cut[1]} s"
    assert list(saved.values()) == [[[], None]], "the next part reads the school whole"

def facts_only(about, *facts):
    """Every word of an About is one of its schedule's own (teams, sport, level, place, night), or one
    of the few that join them."""
    said = set(re.findall(r"[a-z0-9'#]+", " ".join(facts).lower())) | {"hosts", "and", "play", "at", "the", "jv", "c", "squad"}
    return bool(about) and set(re.findall(r"[a-z0-9'#]+", about.lower())) <= said


def t_games_complete():
    """Every game the school readers bring arrives titled by the title-and-place rules, both
    teams named, with an About of its schedule's facts alone (smooth-mornings 06): the
    league's, the CSB/SJU Athletics calendars', and Bound's, Oct 28's long titles among them."""
    league = [i for i in games(league_sample(), LEAGUE_DAY)[0] if "game" in i]
    assert league and all(re.match(r"[A-Z].* .+ vs [A-Z]", i["title"]) and not re.match("(Boys|Girls) ", i["title"]) for i in league), \
        [i["title"] for i in league]
    soccer = next(i for i in league if i["title"] == "Sartell Girls Soccer vs St. Cloud")
    assert soccer["blurb"] == "Varsity girls soccer: Sartell hosts St. Cloud.", soccer["blurb"]
    for i in league:
        assert facts_only(i["blurb"], "varsity", i["title"], i["place"]), i["blurb"]
    # Albany's girls play as River Lakes, which Albany's page listed second at River Lakes Arena (Oct 29's
    # dry run); ROCORI's page lists River Lakes first, and River Lakes hosts (BP app data-audit 05, GM-02).
    row = lambda them, venue, n, team="River Lakes": {
        "lister": "Albany High School", "page": f"{LEAGUE}/group/1/full-schedule", "activity": 133, "family": "Hockey",
        "sport": "Girls Hockey", "day": LEAGUE_DAY + timedelta(n), "time": "7:00 PM", "team": team, "opponent": them,
        "named": False, "venue": venue, "n": 1}
    rocori = lambda them, venue, n: dict(row(them, venue, n), lister="ROCORI High School")
    hockey = games([row("River Lakes", "River Lakes Arena", 1, team="Detroit Lakes"), row("Fergus Falls", "Fergus Falls Ice Arena", 2),
                    row("Brainerd", "Essentia Health Sports Center", 3), rocori("Detroit Lakes", "River Lakes Arena", 1),
                    rocori("Fergus Falls", "Fergus Falls Ice Arena", 2)], LEAGUE_DAY)[0]
    assert [(i["title"], i["blurb"]) for i in hockey] == [("River Lakes Girls Hockey vs Detroit Lakes", "Varsity girls hockey: "
                                                          "River Lakes hosts Detroit Lakes.")], hockey
    # A section game on a third school's ground: the venue's school plays in neither team, so nobody hosts
    # and the title names both, as every game's does (review of 06d3b8e0: "Eden Valley-Watkins hosts Albany" at Sartell).
    section = [dict(row("Eden Valley-Watkins", "Sartell High School", 4, team="Albany"), sport="Girls Basketball", activity=7),
               dict(row("Albany", "Sartell High School", 4, team="Eden Valley-Watkins"), sport="Girls Basketball", activity=7,
                    lister="Eden Valley-Watkins High School")]
    assert [(i["title"], i["blurb"], i["source_name"]) for i in games(section, LEAGUE_DAY)[0]] == [
        ("Albany Girls Basketball vs Eden Valley", "Varsity girls basketball: Albany and Eden Valley-Watkins play.", "Albany High School")], games(section, LEAGUE_DAY)[0]
    campus = [i for i in pathify_items(json.loads(sample("csbsju-events.json")), {"_name": "x"},
                                       {"url": "https://my.csbsju.edu/api"}, TODAY) if "Athletics" in i["source_name"]]
    raw = {str(r["id"]): r for r in json.loads(sample("csbsju-events.json"))}
    assert [(i["title"], i["blurb"]) for i in campus] == [
        ("CSB Soccer vs Hamline: Senior Night", "Soccer: Saint Benedict hosts Hamline. Senior Night."),
        ("SJU Soccer vs UW-River Falls", "Soccer: Saint John's hosts UW-River Falls."),
        ("SJU Football vs Concordia: Homecoming",
         "Football: Saint John's hosts Concordia. Homecoming.")], campus
    for i in campus:
        r = raw[i["source_uid"]]
        assert facts_only(i["blurb"], r["title"], r["location"]), i
    # A calendar the reader doesn't know yet is read, never a stop (review of 06d3b8e0).
    club = pathify_items([{"id": 9, "title": "Club Hockey vs Bemidji State", "location": "Collegeville, Minn., Sexton Arena",
                           "calendar": {"name": "Club Athletics"}, "start_date": "2026-10-20T00:00:00Z", "all_day": False}],
                         {"_name": "x"}, {"url": "https://my.csbsju.edu/api"}, TODAY)
    assert [(i["source_name"], i["title"], i["blurb"]) for i in club] == [
        ("CSB SJU Club Athletics", "Club Hockey vs Bemidji State", None)], club
    # A playoff round in the opponent's place (Oct 29's dry run): no team "TBD" hosted.
    assert [campus_game(t, "St. Joseph, Minn., CSB Stadium", "CSB Athletics")[1] for t in (
        "College of Saint Benedict Soccer vs MIAC Quarterfinals", "College of Saint Benedict Soccer vs TBD - MIAC Semifinals")] \
        == ["Soccer: Saint Benedict hosts the MIAC Quarterfinals.",
            "Soccer: Saint Benedict hosts the MIAC Semifinals."]
    # Oct 28's long game titles, as Bound's calendars give them (the visitors first): the home team
    # first, the boys or girls and the level kept, however long.
    def ev(uid, summary, act, level, place):
        name = act.replace(",", "\\,")
        return (f"BEGIN:VEVENT\r\nDTSTART;TZID=America/Chicago:20261201T174500\r\nGEO:45.4;-94.6\r\n"
                f"LOCATION:{place}\r\nSTATUS:CONFIRMED\r\nSUMMARY:{name}: {summary} ({level})\r\n"
                f"UID:{uid}\r\nX-BND-ACTIVITYKEY:{act.split(',')[0].lower()}\r\nX-BND-ACTIVITYLEVEL:{level}\r\n"
                f"X-BND-ACTIVITYNAME:{name}\r\nEND:VEVENT\r\n")
    calendars = {
        "Sauk Rapids-Rice High School": [
            ev("s1", "North Junior High vs Sauk Rapids-Rice", "Basketball, Girls", "7th Grade", "Sauk Rapids-Rice Middle School Gym"),
            ev("s2", "St. Cloud Apollo vs Sauk Rapids-Rice", "Basketball, Boys", "C", "Sauk Rapids-Rice High School Auxiliary Gym"),
            ev("s3", "St. Cloud Apollo vs Sauk Rapids-Rice", "Basketball, Boys", "C2", "Sauk Rapids-Rice High School Auxiliary Gym")],
        "Sartell High School": [
            ev("t1", "Sauk Rapids-Rice vs Sartell", "Basketball, Boys", "8th Grade", "Sartell Middle School Gym"),
            ev("t2", "Sartell/Sauk Rapids vs Thief River Falls", "Hockey, Girls", "Junior Varsity", "Huck Olson Memorial Arena"),
            ev("t3", "Sartell/Sauk Rapids vs Willmar", "Hockey, Girls", "Junior Varsity", "Willmar Civic Center"),
            ev("t4", "Detroit Lakes vs Sartell/Sauk Rapids", "Hockey, Girls", "Junior Varsity", "Bernicks Arena")],
        "ROCORI High School": [
            ev("r1", "Prairie Centre vs River Lakes", "Hockey, Boys", "Junior Varsity", "River Lakes Civic Arena"),
            ev("r2", "River Lakes vs Hutchinson", "Hockey, Boys", "Junior Varsity", "Hutchinson Civic Arena"),
            ev("r3", "Little Falls vs ROCORI", "Basketball, Boys", "C", "ROCORI Middle School Gym")],
        # A game on a third school's ground (Whitney, Cathedral's calendar): nobody hosts.
        "Cathedral High School": [
            ev("c1", "Montevideo vs Sauk Rapids-Rice", "Basketball, Boys", "Junior Varsity", "Whitney Recreation Center Gym")]}
    got = {}
    for school, events in calendars.items():
        for i in bound_items("".join(events), {"_name": school}, {"url": "u"}, date(2026, 10, 28)):
            if "game" in i:
                got[i["source_uid"][6:]] = (i["title"], i["blurb"])
    assert {k: t for k, (t, _) in got.items()} == {
        "s1": "Sauk Rapids Girls Basketball vs North · 7th", "s2": "Sauk Rapids Boys Basketball vs Apollo · C-squad",
        "s3": "Sauk Rapids Boys Basketball vs Apollo · C2-squad",
        "t1": "Sartell Boys Basketball vs Sauk Rapids · 8th", "t2": "Thief River Falls Girls Hockey vs Sartell · JV",
        "t3": "Willmar Girls Hockey vs Sartell · JV", "t4": "Sartell Girls Hockey vs Detroit Lakes · JV",
        "r1": "River Lakes Boys Hockey vs Prairie Centre · JV", "r2": "Hutchinson Boys Hockey vs River Lakes · JV",
        "r3": "ROCORI Boys Basketball vs Little Falls · C-squad", "c1": "Sauk Rapids Boys Basketball vs Montevideo · JV"}, got
    assert got["c1"][1] == ("JV boys basketball: Sauk Rapids-Rice and Montevideo play."), got["c1"]
    assert got["s1"][1] == ("7th Grade girls basketball: Sauk Rapids-Rice hosts North Junior High."), got["s1"]
    for uid, (title, about) in got.items():
        source = next(e for es in calendars.values() for e in es if f"UID:{uid}\r" in e)
        assert facts_only(about, source.replace("/", "-")), (title, about)
    # Two long names on a third school's ground, the host line naming neither, keep their boys.
    assert game_title(["Montevideo", "Sauk Rapids-Rice"], "Boys Basketball") == "Montevideo Boys Basketball vs Sauk Rapids"
    assert game_title(["Sartell", "Fergus Falls"], "Girls Soccer") == "Sartell Girls Soccer vs Fergus Falls", \
        "a title that fits is never touched"


def t_town_teams():
    """The town and junior teams' readers on their pages as read 2026-11-21 (2026's baseball season, read as if on
    May 1): games within 20 miles in the next 90 days, one Event for the game two of ours play, posted by the home team;
    no fish fry or camp; the hockey teams' home games from their ticket sites, no season tickets or voucher."""
    joes, poneys = {"_name": "St. Joseph Joes", "_town": "st-joseph-mn"}, {"_name": "Sartell Stone Poneys", "_town": "st-joseph-mn"}
    may = date(2026, 5, 1)
    a = hto_items(sample("hto-joes-2026.html"), joes, {"url": "https://j", "team": "St. Joseph Joes"}, may)
    b = hto_items(sample("hto-poneys-2026.html"), poneys, {"url": "https://p", "team": "Sartell Stone Poneys"}, may)
    games = [i for i in a if i["kind"] == "event"]
    assert len(games) == 16 and a[-1]["kind"] == "schedule" and a[-1]["sources"] == ["St. Joseph Joes"], (len(games), a[-1])
    assert not any("Fish Fry" in g["title"] or "Camp" in g["title"] for g in games)
    first = games[0]
    assert (first["title"], first["start"], first["place"], first["town"], first["blurb"]) == (
        "Joes Baseball vs Gussies", "2026-05-13T18:30:00-05:00", "Schneider Field", "St. Joseph",
        "Baseball: Joes host Gussies."), first
    assert first["game"] == {"sport": "Baseball", "teams": ["St. Joseph Joes", "St. Augusta Gussies"]}
    assert all(g["town"] in NEAR_TOWNS for g in games), "an away game past 20 miles stays out"
    both = [i for i in one_each([dict(i) for i in a + b]) if i["kind"] == "event"
            and set(i["game"]["teams"]) == {"St. Joseph Joes", "Sartell Stone Poneys"}]
    assert [(i["title"], i["source_name"]) for i in both] == [("Joes Baseball vs Stone Poneys", "St. Joseph Joes"),
                                                             ("Stone Poneys Baseball vs Joes", "Sartell Stone Poneys")], both
    assert all("home" not in i and "same" not in i for i in one_each([dict(i) for i in a + b]))
    assert hto_season(date(2026, 11, 21)) == 2027 and hto_season(date(2027, 2, 1)) == 2027
    assert nickname("Granite City Lumberjacks") == "Lumberjacks" and nickname("Albertville Anglers") == "Albertville Anglers"

    nov = date(2026, 11, 21)
    n = igniter_items(sample("norsemen-tickets.html"), {"_name": "St. Cloud Norsemen"},
                      {"url": "https://n", "team": "St. Cloud Norsemen", "venue": "Municipal Athletic Complex",
                       "town": "St. Cloud"}, nov)
    assert len(n) == 14 and (n[0]["title"], n[0]["start"], n[0]["source_uid"]) == (
        "Norsemen Hockey vs Austin Bruins", "2026-11-28T18:30:00-06:00", "igniter:45052"), n[0]
    assert n[-1]["start"].startswith("2027-"), "a day the page writes with no year comes after New Year"
    assert season_day(2, 29, date(2027, 11, 21)) == date(2028, 2, 29) and season_day(2, 29, date(2026, 3, 1)) is None, "Feb 29"
    lj = tix_items(json.loads(sample("lumberjacks-tix.json")), {"_name": "Granite City Lumberjacks"},
                   {"url": "https://t", "team": "Granite City Lumberjacks", "venue": "Sports Arena East",
                    "town": "Sauk Rapids"}, nov)
    assert len(lj) == 9 and (lj[0]["title"], lj[0]["start"]) == ("Lumberjacks Hockey vs MN Vulcans",
                                                                 "2026-11-25T19:30:00-06:00"), lj[0]
    # A nickname names the players (watch-every-place 50: 25 Abouts said "Norsemen hosts").
    assert (n[0]["blurb"], lj[0]["blurb"]) == ("Hockey: Norsemen host Austin Bruins.", "Hockey: Lumberjacks host MN Vulcans."), \
        (n[0]["blurb"], lj[0]["blurb"])
    assert all(i["game"]["teams"][0] == "Granite City Lumberjacks" for i in lj)
    page = tix_items(json.loads(sample("lumberjacks-tix.json")), {"_name": "Granite City Lumberjacks"},
                     {"url": "https://t", "page": "https://www.tix.com/ticket-sales/granitecity/6478", "team":
                      "Granite City Lumberjacks", "venue": "Sports Arena East", "town": "Sauk Rapids"}, nov)
    assert page[0]["source_url"] == "https://www.tix.com/ticket-sales/granitecity/6478/event/" + \
        page[0]["source_uid"].split(":")[1], "a game opens its own ticket page, not the list's data (51)"


TESTS = [t_a_game_is_its_own_schools, t_a_meet_at_st_cloud_state_is_a_school_that_plays, t_closings_wait, t_games_complete, t_gobound, t_sidearm, t_robots, t_ical, t_diocese, t_diocese_repeats, t_pathify, t_roads, t_league_retries, t_kennedy_calendar, t_tech_calendar, t_csbsju_music, t_abbey, t_kennedy_news, t_county, t_rec1, t_rec1_signup_by, t_game_ticket_prices, t_rec1_year_of_a_run, t_rec1_skips_its_days, t_league,
         t_league_tournament_and_moves, t_league_dance_show, t_league_conference_meet, t_league_undecided_opponent, t_league_renamed_venue, t_league_schedule_line, t_league_stops_past_the_part, t_nearby_hosts_are_registry_schools,
         t_league_river_lakes_hosts, t_league_school_rinks_have_a_home_team, t_league_quad_is_a_meet, t_league_meet_is_its_hosts_followers, t_league_dual_is_no_team,
         t_bound_two_varsity_games_one_day,
         t_league_collegeville_and_rocori_gyms, t_a_shared_team_names_both_schools, t_a_games_title_names_both_teams, t_bound_second_game_same_level_same_day, t_bound_level_only_in_description,
         t_read_through_firecrawl, t_failure_in_summary, t_items_fit_the_writer, t_parts, t_part_file, t_town_teams]


def selftest():
    failed = 0
    for t in TESTS:
        try:
            t()
        except Exception as e:
            failed += 1
            print(f"FAIL {t.__name__}: {type(e).__name__}: {e}")
    print(f"{len(TESTS) - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--town", default="st-joseph-mn")
    ap.add_argument("--root", default=".")
    ap.add_argument("--items", help="write the judged items here, one per line, for write_judged.py")
    ap.add_argument("--include-proposed", action="store_true",
                    help="also read proposed entries: a dry run to look at, never a live write (ADR-008)")
    ap.add_argument("--today", help="YYYY-MM-DD; default today in Chicago")
    ap.add_argument("--reader", help="read only the sources with this reader, e.g. mshsl")
    ap.add_argument("--skip-reader", help="read every source but those with this reader")
    ap.add_argument("--part", help="a timed part (morning.py prepare): what each source gave is kept in this "
                                   "file, and --items is written once every source is read")
    ap.add_argument("--minutes", type=float, help="with --part: start no source after this many minutes")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()

    today = date.fromisoformat(args.today) if args.today else datetime.now(LOCAL).date()
    statuses = {"active", "proposed"} if args.include_proposed else {"active"}
    entries = [dict(e, sources=[s for s in e.get("sources") or []
                                if (not args.reader or reader_of(s) == args.reader)
                                and (not args.skip_reader or reader_of(s) != args.skip_reader)])
               for e in load(find_root(args.root))[0] if e.get("_town") == args.town and e.get("status") in statuses]
    part = Part(args.part, deadline(args.minutes), {"sources": {}, "state": {}})
    resume_part(part.saved["state"])
    items, summary = read_all(entries, today, saved=part.saved["sources"], stop=part.stop)
    if args.part:
        part.saved["state"] = part_state()
        part.save()
        every = {source_key(e, s) for e in entries for s in e["sources"] if reader_of(s)}
        left = every - set(part.saved["sources"])
        if left:
            return print(f"[read] run again: {len(every) - len(left)} of {len(every)} sources read")
    shown = [i for i in items if i["kind"] not in ("schedule", "catalog")]
    for i in sorted(shown, key=lambda i: (i["source_name"], i.get("start") or "")):
        print(f"  {i['kind']:<5} {str(i.get('start') or '')[:16]:<16}  {i['title'][:50]:<50} | "
              f"{i['source_name'][:26]:<26} | {(i.get('place') or '')[:36]}")
    for s in summary:
        print(f"[read] {'FAILED' if s['error'] else 'ok':<6} {s['source']} ({s['reader']}): "
              + (s["error"] or f"{s['items']} items") + (f"; {s['note']}" if s.get("note") else ""))
    print(f"[read] {len(shown)} items from {sum(not s['error'] for s in summary)} of {len(summary)} sources")
    if any(i["kind"] == "schedule" for i in items):
        print("[read] every school was read: games missing from their schedules will be marked cancelled")
    if args.include_proposed:
        print("[read] proposed entries included: a dry run to look at, not for a live write (ADR-008)")
    if args.items:
        Path(args.items).write_text("".join(json.dumps(i, ensure_ascii=False) + "\n" for i in items))
        # Each reader's row, for the morning's memory of a failing reader (morning.failing_readers).
        Path(args.items).with_suffix(".readers.json").write_text(json.dumps(summary, default=str))
        print(f"[read] judged items written to {args.items}; next: write_judged.py {args.items} --existing ...")


if __name__ == "__main__":
    main()
