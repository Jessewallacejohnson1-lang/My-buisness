#!/usr/bin/env python3
"""
main_source.py: an Event's own listing on its host's page, the closest page to the truth (BP app watch-every-place 65;
Jesse, 2026-12-09: "go closest to main source"). Before the morning asks Jesse a question (two helpers' times disagree,
two judges differ on a time, a helper's [check] line), it reads the listing. What the listing says wins and goes live,
and the line names the page. Only what no listing answers goes on to the report.

Listings, read for free through the polite fetch (never Firecrawl, never a paid read):
- the campus calendar (my.csbsju.edu/public/events/<id>): its API, CAMPUS_API<id>/
- Bound (source_uid bound:<uid>): the school's iCal export, the one the morning reads (Bound's game pages refuse bots)
- any other page: the JSON-LD Event on it for the card's day
A Facebook or Instagram post is never read (Apify is paid), so those questions still go to Jesse.

The one rule for a new day or start, whoever finds it (agent-architecture 20): time_rule decides, write_time writes it
with the stamp. The parts step, the feed judges and the morning's [check] settle all go through it. The host's newest
post wins over the listing (Jesse, 2026-12-21), so a listing never puts back what a post's fix replaced.

What a listing answers: the day, the start, the end, and a place for a card that has none. A card's place in other
words ("Saint Benedict's Monastery" for "104 Chapel Lane") is no answer either way. A start exactly 12 hours off the
card's is no answer: that is a feed's AM/PM slip, which wrong_times and the readers already keep right.
A move the writer held, its new place in no words of its source's (write_judged.unsaid_move, BP app backlog 52): the
place the listing names wins, the new one or the card's; a listing naming neither, or a Facebook post, leaves it to Jesse.

  python3 sources/scripts/main_source.py --selftest
"""

import json
import re
import sys
import urllib.parse
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from read_events import LOCAL, clock, parse_ics, unescape, when  # noqa: E402
from write_judged import SOCIAL_LINK, parse_clock, words  # noqa: E402

CAMPUS_API = "https://my.csbsju.edu/api/v2/events/unauthenticated/"
CAMPUS_PAGE = re.compile(r"my\.csbsju\.edu/public/events/(\d+)")
LD = re.compile(r"<script[^>]*application/ld\+json[^>]*>(.*?)</script>", re.S | re.I)
TIMES = {"event_date", "start_time", "moved_at"}  # a move mark is answered by the day and start
ANSWERS = TIMES | {"end_at", "location"}


def fetch(url):
    import run
    return run.fetch(url)[1]


def bound_feeds(db):
    """Every Bound iCal export the registry watches."""
    return [r["url"] for r in db.rest("GET", "sources?select=url&url=like.*gobound.com*ical*&status=eq.active") or []]


def at(stamp):
    """A listing's time as a local datetime; one with no zone is the town's clock. A day alone is no time: None."""
    if not stamp or "T" not in str(stamp):
        return None
    t = datetime.fromisoformat(str(stamp).replace("Z", "+00:00"))
    return t.astimezone(LOCAL) if t.tzinfo else t.replace(tzinfo=LOCAL)


def campus(link, read):
    m = CAMPUS_PAGE.search(link or "")
    if not m:
        return None
    row = json.loads(read(f"{CAMPUS_API}{m[1]}/"))
    if row.get("all_day"):
        return None
    return {"page": f"{CAMPUS_API}{m[1]}/", "start": at(row.get("start_date")), "end": at(row.get("end_date")),
            "place": (row.get("location") or "").strip()}


def bound(uid, read, feeds):
    if not (uid or "").startswith("bound:"):
        return None
    want = uid.removeprefix("bound:")
    for feed in feeds:
        for ev in parse_ics(read(feed)):
            if ev.get("UID", ("", ""))[1].strip() == want and "DTSTART" in ev:
                start, all_day = when(ev["DTSTART"])
                end = when(ev["DTEND"])[0] if "DTEND" in ev and not all_day else None
                return None if all_day else {"page": feed, "start": start, "end": end if end and end > start else None,
                                             "place": unescape(ev.get("LOCATION", ("", ""))[1]).strip()}
    return None


def ld_events(page):
    out = []
    def walk(x):
        if isinstance(x, list):
            for y in x:
                walk(y)
        elif isinstance(x, dict):
            kind = x.get("@type")
            if any("Event" in str(k) for k in (kind if isinstance(kind, list) else [kind])):
                out.append(x)
            walk(x.get("@graph"))
    for block in LD.findall(page or ""):
        try:
            walk(json.loads(block))
        except ValueError:
            continue
    return out


def json_ld(link, day, title, read):
    """The page's JSON-LD Event on the card's day; of several, the one naming most of the title's words."""
    if not link or SOCIAL_LINK.search(link):
        return None
    on_day = [e for e in ld_events(read(link)) if (t := at(e.get("startDate"))) and t.date() == day]
    if not on_day:
        return None
    e = max(on_day, key=lambda e: len(words(title) & words(str(e.get("name") or ""))))
    if len(on_day) > 1 and not words(title) & words(str(e.get("name") or "")):
        return None
    place = e.get("location")
    place = (place[0] if isinstance(place, list) and place else place) or {}
    start, end = at(e.get("startDate")), at(e.get("endDate"))
    return {"page": link, "start": start, "end": end if end and end > start else None,
            "place": (place.get("name") if isinstance(place, dict) else str(place) or "").strip()}


def listing(row, read=fetch, feeds=()):
    """The host's own listing of the Event, {page, start, end, place}, or None when it has none we can read."""
    day = date.fromisoformat(str(row["event_date"])[:10])
    try:
        return (campus(row.get("source_url"), read) or bound(row.get("source_uid"), read, feeds)
                or json_ld(row.get("source_url"), day, row.get("title") or "", read))
    except Exception:  # a page that won't answer answers nothing: the question goes on to Jesse
        return None


def settle(row, ask=None, read=fetch, feeds=(), moved_to=None):
    """(the columns to change, the page) when the host's own listing answers every column in `ask` (None: all it can);
    else None. An empty change: the card already says what the listing says. `moved_to`: a move the writer held
    (write_judged.unsaid_move), answered only when the listing names the new place (it wins) or the card's."""
    got = listing(row, read, feeds)
    if not got or not got["start"] or row.get("all_day"):
        return None
    card_day = date.fromisoformat(str(row["event_date"])[:10])
    card_at = parse_clock(row.get("start_time"))
    start = got["start"]
    if card_at and abs((datetime.combine(start.date(), start.time()) - datetime.combine(card_day, card_at))) == timedelta(hours=12):
        return None  # an AM/PM slip in the feed: wrong_times' and the readers' to keep
    answered, change = set(TIMES), {}
    if start.date() != card_day:
        change["event_date"] = start.date().isoformat()
    if start.time().replace(tzinfo=None) != card_at:
        change["start_time"] = clock(start)
    if got["end"]:
        answered.add("end_at")
        card_end = row.get("end_at") and datetime.fromisoformat(str(row["end_at"]).replace(" ", "T"))
        if not card_end or card_end != got["end"]:
            change["end_at"] = got["end"].isoformat()
    if got["place"] and not (row.get("location") or "").strip():
        answered.add("location")
        change["location"] = got["place"]
    if moved_to:
        said, new = words(got["place"]), words(moved_to.split(",")[0])
        if new and new <= said:
            change["location"] = moved_to
        elif not (said and words((row.get("location") or "").split(",")[0]) <= said):
            return None  # neither place, or none: the question goes on to Jesse
        answered.add("location")
    if ask is not None and not set(ask) <= answered:
        return None
    return change, got["page"]


# Who found a new day or start, the one set of names time_rule and write_time take: the host's newest words naming the
# Event and its day (event_parts), its host's own listing (settle), the two feed judges (feed_judge), a tournament's own
# page for its games (tournaments).
BY = BY_POST, BY_LISTING, BY_JUDGES, BY_TOURNAMENT = "post", "listing", "judges", "tournament"
READ_AS = {BY_POST: "host post", BY_LISTING: "host listing", BY_JUDGES: "feed judges", BY_TOURNAMENT: "tournament page"}  # the read_as its stamp leaves
POST = READ_AS[BY_POST]


def q(v):
    return urllib.parse.quote(str(v), safe="")


def double_of(db, card, day):
    """The id of an approved Event from the same host, under the same title, already on `day`, or None: a move there
    makes a copy (BP app backlog 57, the Adoration; the Guitar Ensemble of 2026-12-08)."""
    got = db.rest("GET", f"club_events?select=id&status=eq.approved&source_name=eq.{q(card.get('source_name'))}"
                         f"&title=eq.{q(card['title'])}&event_date=eq.{day}&id=neq.{q(card['id'])}&limit=1") or []
    return got[0]["id"] if got else None


def time_rule(db, card, fix, by, shows=(), made=None):
    """The one rule for a listed Event's new day or start (BP app agent-architecture 20): (the fix to write, None), or
    (None, why not). `card`: the club_events row (id, title, source_name, event_date, start_time, all_day). `by`: who
    found it, one of BY.
    `shows`: the parts this run writes besides the saved ones, as ISO times. `made`: the day an earlier fix was first made,
    when it is made again (event_parts' Sunday follow-up): that is no new word of the host's.
    - A saved show is never dropped: a card at one of its shows (event_parts) moves only to an earlier start, and that
      is no move (the old show still plays).
    - The host's post wins (Jesse, 2026-12-21): a day or start a post's fix replaced comes back only by a newer post,
      never by the listing or the judges, while they still say what it replaced. A fix made again yields to any post
      its host made since.
    - No move makes a copy: the host's Event under this title already on the new day.
    A fix of the end alone passes. The caller writes it with write_time, which leaves the stamp."""
    if by not in BY:
        raise ValueError(f"no finder {by!r}: one of main_source.BY")
    keys = {"event_date", "start_time"} & set(fix)
    if not keys:
        return fix, None
    day, start = str(card["event_date"])[:10], None if card.get("all_day") else parse_clock(card.get("start_time"))
    new_day = str(fix.get("event_date", day))[:10]
    new_start = parse_clock(fix["start_time"]) if "start_time" in fix else start
    after = made and datetime.combine(date.fromisoformat(str(made)[:10]) + timedelta(1), time(0), LOCAL).isoformat()
    if made and db.rest("GET", f"feed_judgments?select=judged_at&event_id=eq.{q(card['id'])}&outcome=eq.fixed"
                               f"&read_as=eq.{q(POST)}&judged_at=gte.{q(after)}&limit=1"):
        return None, f"its host's newer post moved it since {str(made)[:10]}"
    if by != BY_POST:
        same = {"event_date": lambda a, b: str(a)[:10] == str(b)[:10], "start_time": lambda a, b: parse_clock(a) == parse_clock(b)}
        for s in db.rest("GET", f"feed_judgments?select=was&event_id=eq.{q(card['id'])}&outcome=eq.fixed"
                                f"&read_as=eq.{q(POST)}") or []:
            was = s.get("was") or {}
            back = [k for k in sorted(keys) if was.get(k) and same[k](was[k], fix[k])]
            if back:
                return None, f"its host's post moved it from {' '.join(str(was[k])[:10] for k in back)}, and the post wins over its {by}"
    if start:
        at_ = datetime.combine(date.fromisoformat(day), start, LOCAL)
        saved = {datetime.fromisoformat(str(p["starts_at"]).replace(" ", "T"))
                 for p in db.rest("GET", f"event_parts?select=starts_at&event_id=eq.{q(card['id'])}") or []}
        saved |= {datetime.fromisoformat(s) for s in shows}
        if at_ in saved:
            if datetime.combine(date.fromisoformat(new_day), new_start or time(0), LOCAL) > at_:
                return None, f"{clock(at_)} is one of its saved shows"
            fix = {**fix, "moved_at": None}  # it still plays then: nothing moved, nobody Going is told
    if new_day != day and (twin := double_of(db, card, new_day)):
        return None, f"a move to {new_day} would double {twin}"
    return fix, None


def write_time(db, card, fix, by, why):
    """Writes a fix the rule let through, by public.feed_judge: its feed_judgments row keeps what the fix replaced (the
    backlog-55 stamp), so the next re-read keeps the fix while its source still says the old value (writer_wins). Its
    outcome: "fixed", or "left" for an Event the agents never change (a neighbour's, a Group's, a game but by its
    tournament's page)."""
    return db.rest("POST", "rpc/feed_judge", {"p_row": {"event_id": card["id"], "title": card["title"], "read_as": READ_AS[by],
                                                       "outcome": "fixed", "why": why[:600], "fix": fix}})


def said(change, row):
    """The change in words: "start 7 PM to 7:30 PM; end to 3:15 PM"."""
    name = {"event_date": "day", "start_time": "start", "end_at": "end", "location": "place"}
    show = lambda k, v: clock(at(v)) if k == "end_at" and v else v
    return "; ".join(f"{name[k]} {show(k, row.get(k))} to {show(k, v)}" if row.get(k) else f"{name[k]} to {show(k, v)}"
                     for k, v in change.items())


def selftest():
    failed, passed = [], []

    def check(ok, what):
        print(("ok    " if ok else "FAIL  ") + what)
        (passed if ok else failed).append(what)
    # The four questions of the 2026-12-09 morning report, as their listings answered that day.
    pages = {
        f"{CAMPUS_API}5007440/": json.dumps({"start_date": "2026-12-11T01:30:00Z", "end_date": "2026-12-11T02:30:00Z",
                                             "all_day": False, "location": "104 Chapel Lane, Saint Joseph, MN, USA"}),
        f"{CAMPUS_API}4534140/": json.dumps({"start_date": "2026-12-12T00:00:00Z", "end_date": "2026-12-12T03:00:00Z",
                                             "all_day": False, "location": ""}),
        "https://www.gobound.com/mn/schools/saukrapidsrice/calendar/ical": (
            "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nDTEND;TZID=America/Chicago:20261212T151500\r\n"
            "DTSTART;TZID=America/Chicago:20261212T090000\r\nLOCATION:\r\nSUMMARY:Eastview High School Dance Invitational\r\n"
            "UID:h20261208033751651ca640695d28743\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"),
        "https://sbm.example/vigil": ('<script type="application/ld+json">{"@context":"https://schema.org","@graph":[{"@type":"Event",'
                                      '"name":"Vigil for Sister Bernard Heit","startDate":"2026-12-10T19:30:00-06:00",'
                                      '"endDate":"2026-12-10T20:30:00-06:00","location":{"@type":"Place","name":"Chapel"}}]}</script>'),
    }
    read = lambda u: pages[u]
    feeds = ["https://www.gobound.com/mn/schools/saukrapidsrice/calendar/ical"]
    vigil = {"title": "Vigil for Sister Bernard Heit", "event_date": "2026-12-10", "start_time": "7:30 PM",
             "end_at": "2026-12-11T02:30:00+00:00", "location": "Saint Benedict's Monastery",
             "source_url": "https://my.csbsju.edu/public/events/5007440"}
    check(settle(vigil, {"event_date", "start_time"}, read) == ({}, f"{CAMPUS_API}5007440/"),
          "Vigil: the campus listing says 7:30 PM, as the card does: settled, nothing changed")
    magic = {"title": "Magic the Gathering", "event_date": "2026-12-11", "start_time": "6 PM", "end_at": "2026-12-12 03:00:00+00",
             "location": "Clemens Library", "source_url": "https://my.csbsju.edu/public/events/4534140"}
    check(settle(magic, {"start_time", "moved_at"}, read) == ({}, f"{CAMPUS_API}4534140/"),
          "Magic: the campus listing says 6 PM, as the card does (the post's 6:30 PM loses)")
    check(settle({**magic, "start_time": "6:30 PM"}, {"start_time"}, read) == ({"start_time": "6 PM"}, f"{CAMPUS_API}4534140/"),
          "a card off its listing moves to it")
    check(settle({**magic, "start_time": "6 AM"}, None, read) is None, "12 hours off is a feed's AM/PM slip: no answer")
    east = {"title": "Eastview High School Dance Invitational", "event_date": "2026-12-12", "start_time": "9 AM", "end_at": None,
            "location": None, "source_url": "https://gobound.com/direct/noncomps/h2026/show",
            "source_uid": "bound:h20261208033751651ca640695d28743"}
    got = settle(east, None, read, feeds)
    check(got and got[0] == {"end_at": "2026-12-12T15:15:00-06:00"} and said(got[0], east) == "end to 3:15 PM",
          f"Eastview: Bound's iCal gives the end; its place is blank there, so no place: {got}")
    check(settle(east, {"location"}, read, feeds) is None, "a place the listing doesn't give: the question goes on")
    jindo = {"title": "Jindo Music Bingo Night", "event_date": "2026-12-19", "start_time": "7 PM",
             "source_url": "https://www.facebook.com/events/993787359681813/"}
    check(settle(jindo, {"ages"}, read) is None and listing(jindo, read) is None, "Jindo: a Facebook post is never read")
    check(settle({**magic, "start_time": "6 PM"}, {"ages"}, read) is None, "ages: no listing answers them")
    ld = {**vigil, "source_url": "https://sbm.example/vigil", "start_time": "7 PM", "end_at": None, "location": ""}
    got = settle(ld, None, read)
    check(got == ({"start_time": "7:30 PM", "end_at": "2026-12-10T20:30:00-06:00", "location": "Chapel"}, "https://sbm.example/vigil"),
          f"JSON-LD: start, end and a blank place from the page: {got}")
    check(said(got[0], ld) == "start 7 PM to 7:30 PM; end to 8:30 PM; place to Chapel", said(got[0], ld))
    check(settle({**ld, "event_date": "2026-12-11"}, None, read) is None, "no Event on the card's day on the page: no answer")
    check(settle(vigil, None, lambda u: (_ for _ in ()).throw(OSError("403"))) is None, "a page that won't answer: no answer")
    # The writer's held move (write_judged.unsaid_move, BP app backlog 52): the place the host's own listing names wins.
    show = {"title": "The Magic of Motown", "event_date": "2026-12-10", "start_time": "7:30 PM", "end_at": None,
            "location": "Humphrey Auditorium, Collegeville", "source_url": "https://sbm.example/vigil"}
    hall = lambda place: lambda u: pages[u].replace('"name":"Chapel"', f'"name":"{place}"')
    check(settle(show, None, hall("Great Hall"), moved_to="Great Hall, Collegeville")
          == ({"end_at": "2026-12-10T20:30:00-06:00", "location": "Great Hall, Collegeville"}, "https://sbm.example/vigil"),
          "a held move its host's listing names: the new place wins")
    check(settle(show, None, hall("Stephen B. Humphrey Auditorium"), moved_to="Great Hall, Collegeville")
          == ({"end_at": "2026-12-10T20:30:00-06:00"}, "https://sbm.example/vigil"), "the listing names the old place: it stays")
    check(settle(show, None, hall("Quad 264"), moved_to="Great Hall, Collegeville") is None
          and settle(show, None, hall(""), moved_to="Great Hall, Collegeville") is None,
          "the listing names neither place, or no place: the question goes on")
    check(settle({**show, "source_url": "https://www.facebook.com/events/1382973853614119/"}, None, read,
                 moved_to="Great Hall, Collegeville") is None, "a Facebook-only Event stays a question for Jesse")
    # The one rule for a new day or start (agent-architecture 20), on research 15's four cases.
    from morning_run import FakeDb
    prep = {"id": "c1", "title": "Upper School Christmas Concert", "source_name": "St. John's Prep",
            "event_date": "2026-12-07", "start_time": "1:30 PM", "all_day": False}
    shows = [{"starts_at": "2026-12-07T19:30:00+00:00"}, {"starts_at": "2026-12-08T01:00:00+00:00"}]  # 1:30 and 7 PM
    db = FakeDb(answers={"event_parts": shows})
    check(time_rule(db, prep, {"start_time": "7 PM"}, "judges")
          == (None, "1:30 PM is one of its saved shows"), "Prep: the judges' 7 PM never drops the saved 1:30 PM show")
    check(time_rule(db, dict(prep, start_time="7 PM"), {"start_time": "1:30 PM"}, "post")
          == ({"start_time": "1:30 PM", "moved_at": None}, None), "Prep: the post's 1:30 PM show first; 7 PM still plays, no move")
    check(time_rule(FakeDb(), dict(prep, start_time="7 PM"), {"start_time": "1:30 PM"}, "post")
          == ({"start_time": "1:30 PM"}, None), "no saved show: a plain fix")
    check(time_rule(FakeDb(), dict(prep, start_time="7 PM"), {"start_time": "1:30 PM"}, "post",
                    shows=["2026-12-07T13:30:00-06:00", "2026-12-07T19:00:00-06:00"])
          == ({"start_time": "1:30 PM", "moved_at": None}, None), "this run's parts count as saved shows")
    check(time_rule(db, prep, {"end_at": "2026-12-07T15:00:00-06:00"}, "judges")
          == ({"end_at": "2026-12-07T15:00:00-06:00"}, None), "an end alone moves no show")
    magic = {"id": "m1", "title": "Magic the Gathering", "source_name": "CSB/SJU", "event_date": "2026-12-11",
             "start_time": "6:30 PM", "all_day": False}
    stamped = FakeDb(answers={"feed_judgments": [{"was": {"event_date": "2026-12-11", "start_time": "6 PM"}}]})
    check(time_rule(stamped, magic, {"start_time": "6 PM"}, "listing")
          == (None, "its host's post moved it from 6 PM, and the post wins over its listing"),
          "Magic: the host's post (6:30 PM) wins over the campus listing's 6 PM (Jesse, 2026-12-21)")
    check(any("read_as=eq.host%20post" in p for _, p, _ in stamped.calls), "only the post's stamps count")
    check(time_rule(stamped, magic, {"start_time": "6 PM"}, "judges")[0] is None, "the judges don't put it back either")
    check(time_rule(stamped, magic, {"start_time": "7 PM"}, "listing") == ({"start_time": "7 PM"}, None),
          "a listing that changed since (a third time) is the host's newest word")
    check(time_rule(stamped, magic, {"start_time": "6 PM"}, "post") == ({"start_time": "6 PM"}, None),
          "a newer post may move it back")
    guitar = {"id": "g1", "title": "Guitar Ensemble & Studio Concert", "source_name": "CSB SJU Music", "event_date": "2026-12-11",
              "start_time": "7:30 PM", "all_day": False}
    twin = FakeDb(answers={"club_events": lambda m, p, b: [{"id": "g2"}] if "event_date=eq.2026-12-14" in p else []})
    check(time_rule(twin, guitar, {"event_date": "2026-12-14"}, "post") == (None, "a move to 2026-12-14 would double g2"),
          "Guitar Ensemble: a move onto the day that already has it makes no copy")
    check(time_rule(twin, guitar, {"event_date": "2026-12-15"}, "post") == ({"event_date": "2026-12-15"}, None),
          "a move onto a free day goes")
    wrote = FakeDb(answers={"rpc/feed_judge": "fixed"})
    check(write_time(wrote, magic, {"start_time": "6:30 PM"}, "post", "from https://www.instagram.com/p/m/: " + "x" * 700)
          == "fixed" and wrote.calls[0][:2] == ("POST", "rpc/feed_judge")
          and {k: v for k, v in wrote.calls[0][2]["p_row"].items() if k != "why"}
          == {"event_id": "m1", "title": "Magic the Gathering", "read_as": "host post", "outcome": "fixed",
              "fix": {"start_time": "6:30 PM"}} and len(wrote.calls[0][2]["p_row"]["why"]) == 600,
          "the fix goes through public.feed_judge, which leaves the stamp (backlog 55)")
    for by in BY:
        try:
            got = write_time(FakeDb(answers={"rpc/feed_judge": "fixed"}), magic, {"end_at": None}, by, "x")
        except KeyError as e:
            got = f"KeyError {e}"
        check(got == "fixed", f"write_time takes every finder in BY: {by}: {got}")
    try:
        time_rule(FakeDb(), magic, {"start_time": "6 PM"}, "posts")
        check(False, "an unknown finder must be refused")
    except ValueError:
        check(True, "an unknown finder is refused, not read as a judge")
    print(f"{len(passed)} passed, {len(failed)} failed")
    return not failed


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        sys.exit(0 if selftest() else 1)
    print(__doc__)
