#!/usr/bin/env python3
"""
event_parts.py: the parts of an Event at a time its host wrote: an artist talk, a reception, Santa's arrival (BP app
docs/plans/happening-now, ticket 03; event-schedule 01). Every Event, a festival evening as much as a week-long
exhibit, gets its pages read each morning; while a part is on, the app shows its Event as live (happening-now 04).

`prepare` takes every approved Event (games aside) still running or starting within LOOKAHEAD days and reads each one's
pages through the registry's polite fetch, each page once and never through Firecrawl (a paid read): its own page (when
its link is a calendar's list page, also the page its row there links to: own_page), the pages that mentioned it, and
its host's watched pages. A Facebook or Instagram page is never fetched (Apify is paid): in
its place come the host's own words the social read saved with its mention (event_mentions.host_words: a Facebook
event's When line and About, a post's text; the When line, its own times, is left out). A long page keeps only the passages naming the Event. The free check: only an Event
whose passages state a clock time besides its own start and end goes on, at most MAX a morning, the soonest first, to
one batch for two helpers (sources/models/event-part.md), each on its own. One line says how many were candidates,
passed, were sent and were left by the cap; keep puts it in the morning report.

`keep`, a step of `morning.py finish`, writes a part only where both helpers found it on the same day at the same start,
each quoting the host's words with that time, inside the Event's days. Never a guess (Jesse, 2026-11-09: two separate
agent checks agreeing may write live). A part on the day, start and place of an Event already listed points at it
(`same_as`) rather than making a double (Jesse, 2026-11-05). The part's day must be the host's too: the quote names its
date, or a weekday the Event's days hold once, or the Event has one day only. Each Event read has its new parts
written, then the old ones from the pages and posts both helpers quoted again taken away (the host's newer words no
longer give them); a part saved from words not read again stays (agent-architecture 20: no check drops a show another
saved), and one only a helper named parts for is left as it was. A part with no end runs 1
hour: get_event_parts applies it.

Times (event-schedule 04; Jesse, 2026-12-07: "used in the process of creating events and does weekly checks and follow
up on work"). St. John's Prep's Christmas concert showed 7 PM; its 1:30 PM show was only in a Facebook post at 10 AM on
its day. So the host's newest posts are read too (host_posts): the social watch's own reads of the last READ_WITHIN,
which cost nothing more, and one small paid read (`bp-times-<kind>`) of the host pages it has not read that lately.
- At creation: each Event saved this morning goes to the helpers with its host's site or calendar and newest posts,
  whenever it has a page besides its own.
- Sunday sweep: every Event in the next SWEEP_DAYS against its host's newest posts; a missing show becomes a part.
- Follow-up (Sunday): last week's "Time fixed" and "Times disagree" lines, read back from the morning reports
  (morning_reports), go to the helpers first; a fix that came undone is made again, one that held is closed.
- Day of a show (noon, `prepare --shows`, its own routine: sources/models/shows.md): each show (SHOW) starting today or
  tomorrow, against its host's newest posts read fresh for pay (fresh: a post since last night's read is the one
  that matters), so a show is read the day before and on its day. `keep --noon` adds its lines to today's report.
Besides parts, each helper gives the Event's own day and start when the host's newest words differ from the card
(`when`). Both alike: the card moves there ("Time fixed"), not as a move when its old start is still one of its shows.
One alone, or two that differ: the Event's own listing on its host's page settles it first (main_source.py,
watch-every-place 65): its time wins, a fix or a "Times settled" line. No listing that answers: a "Times disagree" line,
and the card stays. Every fix goes through the one time rule (main_source.time_rule: a saved show is never dropped, no
copy, the host's post wins over its listing) and is written stamped (write_time), so a re-read can't undo it. A show's
performances are each a part, its listed start too. The post a kept part or fix quotes is kept as the host's words on a mention, so later mornings read it.

  python3 sources/scripts/event_parts.py prepare
  python3 sources/scripts/event_parts.py prepare --sunday     (the Sunday sweep, any day: a dry run's measure)
  python3 sources/scripts/event_parts.py prepare --shows      (the noon check of today's and tomorrow's shows)
  python3 sources/scripts/event_parts.py keep --noon          (its keep, its lines added to today's morning report)
  python3 sources/scripts/event_parts.py keep --dry-run
  python3 sources/scripts/event_parts.py --selftest
"""

import argparse
import html
import json
import re
import sys
import urllib.parse
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path
from time import monotonic

sys.path.insert(0, str(Path(__file__).resolve().parent))
import registry  # noqa: E402
import main_source  # noqa: E402
import run  # noqa: E402
from batch import json_lines  # noqa: E402
from db import DbError  # noqa: E402
from read_events import CLOCK, LOCAL  # noqa: E402
from two_checks import agree, record_rest  # noqa: E402
from write_judged import PLACE_STOP, SOCIAL_LINK, parse_clock, same_place, words  # noqa: E402

def times_in(text):
    """Every clock time the words state: a time is read only where the host wrote it, never from "afternoon"."""
    out = set()
    for h, m, h2, m2, half in CLOCK.findall(text or ""):
        pm = half.lower() == "p"
        for hh, mm in ((h, m), (h2, m2)):
            if hh and 1 <= int(hh) <= 12 and int(mm or 0) < 60:
                out.add(time(int(hh) % 12 + (12 if pm else 0), int(mm or 0)))
    if re.search(r"\bnoon\b", text or "", re.I):
        out.add(time(12))
    return out


MONTHS = ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec")
DATE = re.compile(r"\b(" + "|".join(MONTHS) + r")[a-z]*\.?\s+(\d{1,2})(?!\d)|\b(\d{1,2})/(\d{1,2})\b", re.I)
WEEKDAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")


def days_in(text):
    """Every (month, day) the words state: "Nov. 12", "November 12", "11/12"."""
    out = set()
    for mon, d, m2, d2 in DATE.findall(text or ""):
        month, day = (MONTHS.index(mon.lower()[:3]) + 1, int(d)) if mon else (int(m2), int(d2))
        if 1 <= month <= 12 and 1 <= day <= 31:
            out.add((month, day))
    return out


def day_pinned(day, quote, event):
    """Whether the host's words give the part's day, never a guess: they name its date; or a weekday the Event's days
    hold only once; or the Event has one day only and the words name no other. A date for another day is no part."""
    dates = days_in(quote)
    if dates:
        return (day.month, day.day) in dates
    first, last = event["starts"].date(), (event["ends"] - timedelta(microseconds=1)).date()
    if first == last:
        return not re.search(r"\b(" + "|".join(WEEKDAYS) + r")\b", quote or "", re.I) \
            or re.search(rf"\b{WEEKDAYS[day.weekday()]}\b", quote, re.I) is not None
    named = re.search(rf"\b{WEEKDAYS[day.weekday()]}\b", quote or "", re.I)
    return bool(named) and sum((first + timedelta(i)).weekday() == day.weekday()
                               for i in range((last - first).days + 1)) == 1


def stated(answer, event):
    """(day, start, end or None) of one helper's part when its quote states the start and gives the day; else None."""
    try:
        day = date.fromisoformat(str(answer.get("day"))[:10])
    except ValueError:
        return None
    start, end = parse_clock(answer.get("start")), parse_clock(answer.get("end") or "")
    said = times_in(answer.get("quote"))
    if not start or start not in said or not day_pinned(day, answer.get("quote"), event):
        return None
    return day, start, end if end in said and end > start else None


def same_as(event, starts, existing, quote=""):
    """The id of an Event already listed on the part's day, at its start and place, else None: that Event stays, and
    the part points at it rather than making a double (Jesse, 2026-11-05). No place on either side counts as the
    Event's own. A festival's part is often somewhere else than the festival ("Downtown"), so the part's place is also
    the one its host's words name: words naming most of the listed Event's title and its place count too ("Tree
    Lighting at 7 pm on the Church of Saint Joseph lawn" is WinterWalk Tree Lighting there)."""
    here, said = words(event.get("location"), PLACE_STOP), words(quote)
    for e in existing:
        there, named = words(e.get("location"), PLACE_STOP), words(e.get("title"))
        if (str(e.get("event_date"))[:10] == starts.date().isoformat() and parse_clock(e.get("start_time")) == starts.time()
                and (not (here and there) or same_place(here, there)
                     or bool(e.get("place_entry_id")) and e.get("place_entry_id") == event.get("place_entry_id")
                     or bool(named) and len(named & said) / len(named) > 0.5 and same_place(there, said))):
            return e["id"]
    return None


def judge(event, a, b, existing=(), record=None):
    """(parts to write, report lines) for one Event from its two helpers' answers. A part is kept only where both
    helpers found it on the same day at the same start, each quoting the host's words with that time and that day. Its
    end when the other helper gave the same end at that start (a festival has several parts at 6 PM, each its own end).
    Both found it: Two-checks' `both` rule, each helper answering whether it found that day and start (and end).
    `record` gets each settle's split row."""
    said = [{got for got in (stated(x, event) for x in xs) if got} for xs in (a, b)]
    found = lambda key: agree("Did you find a part of this Event on this day, at this start (and end)?",
                              f"{event['id']} " + " ".join(map(str, key)),
                              [lambda q, i, k=key, s=s: k in {got[:len(k)] for got in s} for s in said],
                              agent="event parts", record=record)
    kept, left = [], []
    for x in a:
        got = stated(x, event)
        if not got:
            left.append(f"no stated time and day in {x.get('quote')!r}")
            continue
        if not found(got[:2]):
            left.append(f"only one helper found {x.get('title')!r} on {got[0]} at {x.get('start')}")
            continue
        day, start, end = got
        starts = datetime.combine(day, start)
        if not event["starts"] <= starts < event["ends"]:
            left.append(f"{x.get('title')!r} on {day} at {x.get('start')} is outside the Event's days")
            continue
        kept.append({"event_id": event["id"], "title": str(x.get("title")).strip(),
                     "starts_at": starts.replace(tzinfo=LOCAL).isoformat(),
                     "ends_at": datetime.combine(day, end).replace(tzinfo=LOCAL).isoformat() if end and found(got) else None,
                     "source_url": x.get("page") or "", "source_line": str(x.get("quote")).strip(),
                     "same_as": same_as(event, starts, existing, x.get("quote"))})
    return kept, left


# --- Which Events, and their pages ------------------------------------------------------------------------------

SHOW = re.compile(r"\b(concerts?|plays?|musicals?|recitals?|tours?|films?|movies?|showings?|theat(er|re)|ballet|opera"
                  r"|(?<!\bart )(?<!\bcraft )(?<!\btrade )shows?)\b", re.I)  # an art, craft or trade show runs all day
POSTS_READ = 5              # newest posts a paid read takes a host page
POSTS_CAP = 0.50            # USD a paid run of each kind, the least Apify takes; alfalfa bills $0.0018 a Facebook post,
                            # topapi $0.0004 an Instagram one, nothing for a page with no new post
READ_WITHIN = timedelta(days=2)  # a host page the social watch read this lately: its saved posts, no paid read
PAID_BACK = timedelta(days=8)    # how far back a paid read reaches: a weekly page's last read was a week ago
SHOW_DAYS = 1               # the noon check: shows starting today or tomorrow, so each is read the day before and its day
FRESH_BACK = timedelta(days=2)   # how far back the noon check's paid read reaches
SWEEP_DAY = 6               # Sunday (weekday 6): the sweep and the follow-up
SWEEP_DAYS = 14             # the sweep's days ahead
SWEEP_MAX = 50              # Events the sweep sends besides the new and followed-up ones
NEW_MAX = 40                # new and followed-up Events sent a morning; the rest wait for Sunday's sweep
LOOKAHEAD = 7               # days ahead an Event starting soon is read
MAX = 25                    # Events sent to the helpers a morning, the soonest first; the rest wait for tomorrow
PAGE_CHARS = 6000           # a page's words a helper gets
FETCH_MINUTES = 6           # the morning stops a command at 10: pages not fetched by then wait, the soonest Events' first
AROUND = 3                  # lines kept either side of one naming the Event, on a page longer than PAGE_CHARS
READINGS = ("parts.jsonl", "parts-2.jsonl")  # the two helpers' answers
DONE = {"done": True}       # each helper's last line (event-part.md): it read the whole batch, parts or none
SOCIAL = SOCIAL_LINK


def span(row):
    """(start, end) of an Event as local naive datetimes; with no end, the end of its day."""
    day = date.fromisoformat(str(row["event_date"])[:10])
    at = None if row.get("all_day") else parse_clock(row.get("start_time"))
    end = row.get("end_at") and datetime.fromisoformat(str(row["end_at"]))
    return (datetime.combine(day, at or time(0)),
            end.astimezone(LOCAL).replace(tzinfo=None) if end else datetime.combine(day + timedelta(1), time(0)))


def is_show(event):
    """A show, by what the Event is ("Concert"), else its title."""
    return bool(SHOW.search(event.get("what") or event.get("title") or ""))


def candidates(db, today, days=LOOKAHEAD):
    """Every approved Event running today or starting within `days`, the soonest first. Games aside: two teams
    playing have no parts, and their schedule pages are all other games' times."""
    rows = db.rest("GET", "club_events?select=id,title,what,event_date,start_time,end_at,all_day,location,place_entry_id,source_name,source_url,source_uid"
                          f"&status=eq.approved&cancelled_at=is.null&sport=is.null"
                          f"&or=(end_at.gte.{today},and(end_at.is.null,event_date.gte.{today}))"
                          f"&event_date=lte.{today + timedelta(days)}&order=event_date,id") or []
    out = [{**r, "starts": s, "ends": e} for r in rows for s, e in [span(r)] if e > datetime.combine(today, time(0))]
    return sorted(out, key=lambda e: e["starts"])


def new_events(db, today):
    """The Events saved this morning (made since local midnight) still to come, games aside: the check at creation."""
    since = urllib.parse.quote(datetime.combine(today, time(0), LOCAL).isoformat())
    rows = db.rest("GET", "club_events?select=id,created_at,title,what,event_date,start_time,end_at,all_day,location,"
                          f"place_entry_id,source_name,source_url,source_uid&status=eq.approved&cancelled_at=is.null&sport=is.null&created_at=gte.{since}"
                          f"&or=(end_at.gte.{today},and(end_at.is.null,event_date.gte.{today}))&order=event_date,id") or []
    return [{**r, "starts": s, "ends": e} for r in rows for s, e in [span(r)]]


TIME_FIXED = re.compile(r"^- Time fixed(?: again)?: (.+?) \(Event ([0-9a-f-]{36})\): .*? to (\d{4}-\d\d-\d\d) "
                        r"(\d{1,2}(?::\d\d)? [AP]M)\b")
TIMES_DISAGREE = re.compile(r"^- Times disagree: (.+?) \(Event ([0-9a-f-]{36})\)")


def last_week(db, today):
    """Last week's "Time fixed" and "Times disagree" lines, read back from the morning reports (the follow-up's list:
    morning_reports keeps every morning's report, so nothing new is stored). A later fix settles an earlier line."""
    fixed, disagree = {}, {}
    for r in db.rest("GET", f"morning_reports?select=day,report&day=gte.{today - timedelta(7)}&day=lt.{today}&order=day") or []:
        for line in (r.get("report") or "").splitlines():
            if m := TIME_FIXED.match(line):
                fixed[m[2]] = {"title": m[1], "day": m[3], "start": m[4], "on": str(r["day"])[:10],
                               "by": main_source.BY_LISTING if '"its host\'s own listing"' in line else main_source.BY_POST}
                disagree.pop(m[2], None)
            elif m := TIMES_DISAGREE.match(line):
                disagree[m[2]] = m[1]
    return {"fixed": fixed, "disagree": disagree}


def own_words(words):
    """A mention's saved host words without a Facebook event's opening "When:" line (social.post_pages): that line is the
    Event's own start and end, and against a card with no end it read as a part to look for (BP app backlog 96)."""
    return re.sub(r"\AWhen: [^\n]*\n*", "", words or "")


def more_times(event, pages):
    """The free check, no model and no paid read: whether the Event's passages state a clock time besides its own start
    and end. "4 – 8 PM" alone is the Event itself; "Santa arrives 4:30 PM" is a part to look for. Its own page (the
    one its row on a list page links to as well, or the host's words saved for it) counts whole; another page only near
    a line naming the Event, so a shop's hours or the
    next Event on a host's calendar don't send it to the helpers (Jesse, 2026-11-15: 35 passes a morning became 21)."""
    said = set()
    for p in pages or []:
        mine = p.get("own") or p.get("url") == event.get("source_url")
        said |= times_in(p["text"] if mine else naming(p["text"], event["title"]))
    return bool(said - {event["starts"].time(), event["ends"].time()})


def naming(text, title):
    """Only the lines naming the Event (two of its title's words) and AROUND either side."""
    want = words(title)
    lines = text.splitlines()
    near = {j for i, ln in enumerate(lines) if len(want & words(ln)) >= min(2, len(want))
            for j in range(i - AROUND, i + AROUND + 1)}
    return "\n".join(lines[i] for i in sorted(near) if 0 <= i < len(lines))


def passages(text, title):
    """A short page whole; a long one only the lines naming the Event and AROUND either side."""
    return text if len(text) <= PAGE_CHARS else naming(text, title)[:PAGE_CHARS]


def no_firecrawl(url, fmt="markdown"):
    raise RuntimeError("not read through Firecrawl: the step reads no paid page")


def polite(url):
    return run.read_page(url, "website", scrape=no_firecrawl)[1]


def raw_page(url):
    """A page as its site sent it, links and all, through the same polite fetch (robots.txt, one request at a time)."""
    return run.fetch(url)[1]


def plain(url):
    """A page's address without http(s), www and a last "/": one page however its link was saved. What follows "?" stays:
    stjosephmn.gov/Calendar.aspx?EID=2283 and ?EID=2103 are two Events' own pages."""
    return re.sub(r"^https?://(www\.)?", "", (url or "").lower()).rstrip("/")


LINK = re.compile(r"""(?is)<a\b[^>]*?\bhref\s*=\s*["']([^"'#]+)[^>]*>(.*?)</a>""")


def own_page(raw, url, title):
    """The Event's own page when its link `url` is a calendar's list page: the one link there whose words are the
    Event's title, to another page of that site. ccsprek12.org/events' row for SJCS Christmas Program gave "1:00 PM
    8:00 PM"; "Two Programs: 1:00 PM and 6:00 PM" was on /events/sjcs-christmas-program (BP app event-schedule 04, parts
    from detail pages). Two rows of one title to two pages, or no such row: None, never a guess."""
    want = words(title)
    to = {urllib.parse.urljoin(url, html.unescape(href).strip()) for href, text in LINK.findall(raw or "")
          if want and words(run.to_text(text)) == want}
    to = {u for u in to if site(u) == site(url) and plain(u) != plain(url)}
    return to.pop() if len(to) == 1 else None


def is_its_page(text, event):
    """Whether the page a row linked to is this Event's: it names the Event and one of its days, in its year when the
    page's dates name years (a footer's "© 2024" or a phone number is no date). A list page keeps old rows too (milkandhoneyciders.com/events: "Yule Burn" of January 2025 beside
    2027's), and last year's page gives last year's times."""
    first, last = event["starts"].date(), (event["ends"] - timedelta(microseconds=1)).date()
    days = {((first + timedelta(i)).month, (first + timedelta(i)).day) for i in range(max(0, (last - first).days) + 1)}
    years = {y for line in text.splitlines() if DATE.search(line) for y in re.findall(r"\b20\d\d\b", line)}
    return bool(naming(text, event["title"]).strip() and days & days_in(text)
                and (not years or {str(first.year), str(last.year)} & years))


def mentions_of(db, ids):
    """The Events' mentions: each link, and the host's words a social read saved with it. Before the words' column is
    live (event-schedule 01's migration waits for Jesse's yes), the links alone."""
    out = []
    for i in range(0, len(ids), 50):  # a short enough address for each read
        inside = ",".join(ids[i:i + 50])
        try:
            out += db.rest("GET", f"event_mentions?select=event_id,source_url,host_words&event_id=in.({inside})") or []
        except DbError:
            out += db.rest("GET", f"event_mentions?select=event_id,source_url&event_id=in.({inside})") or []
    return out


def site(url):
    return urllib.parse.urlsplit(url or "").netloc.lower().removeprefix("www.")


def pages_of(db, events, read=polite, minutes=FETCH_MINUTES, posts=(), raw=raw_page):
    """(each Event's pages to read as [{url, text}], how many pages time left unfetched): its own, those that mentioned
    it, its host's watched ones. Each page is fetched once however many Events it serves, the soonest Events' first, for
    `minutes` at most; a Facebook or Instagram page never is, its saved words stand in. `posts`: the shows' hosts' newest
    posts (host_posts), each a page of its host's Events. An Event whose link is a list page (a page its place has
    watched, or another Event here links to as well) also gets its own page, the one its row links to (own_page): the
    list page's links are read through `raw`, once, and the page they give must name the Event and its day (is_its_page)."""
    stop, late = monotonic() + minutes * 60, set()

    def once(u, kept, get):
        """`u` through `get`, once however many Events it serves: "" when it can't be read (one line; the Event's
        other pages are still read) or the minutes are up."""
        if u not in kept and monotonic() > stop:
            late.add(u)
        elif u not in kept:
            try:
                kept[u] = get(u)
            except Exception as ex:
                kept[u] = ""
                print(f"[parts] {u}: {' '.join(str(ex).split())[:120]}")
        return kept.get(u, "")
    mentioned = mentions_of(db, [e["id"] for e in events])
    hosts = ",".join(sorted({e["place_entry_id"] for e in events if e.get("place_entry_id")})) or "none"
    hosted = db.rest("GET", f"sources?select=entry_id,url&entry_id=in.({hosts})&status=eq.active&method=eq.fetch") or []
    fetched, linked, out = {}, {}, {}
    links = [plain(e.get("source_url")) for e in events]
    for e in events:
        mine = [m for m in mentioned if m["event_id"] == e["id"]]
        placed = [h["url"] for h in hosted if h["entry_id"] == e.get("place_entry_id")]
        urls = [e.get("source_url")] + [m["source_url"] for m in mine] + placed
        # The Event's own page on a site none of its place's pages are on: the place is a hall another group meets
        # in (the Rod and Gun Club at the Legion, backlog 69), so the place's pages and posts are another host's.
        own = e.get("source_url") or ""
        away = bool(placed) and bool(own) and not SOCIAL.search(own) and site(own) not in {site(u) for u in placed}
        ours = {own} | {m["source_url"] for m in mine}
        got = [{"url": p["url"], "text": passages(p["text"], e["title"]), "elsewhere": away} for p in posts
               if p.get("entry_id") == e.get("place_entry_id") and p["url"] not in urls]
        for u in dict.fromkeys(u for u in urls if u):
            if SOCIAL.search(u):
                text = own_words(next((m["host_words"] for m in mine if m["source_url"] == u and m.get("host_words")), ""))
            else:
                text = once(u, fetched, read)
            text = passages(text, e["title"]) if text else ""
            if text.strip():
                got.append({"url": u, "text": text, "elsewhere": away and u not in ours})
            if u == own and text and not SOCIAL.search(u) and (plain(u) in map(plain, placed) or links.count(plain(u)) > 1):
                row = own_page(once(u, linked, raw), u, e["title"])
                text = once(row, fetched, read) if row and plain(row) not in map(plain, filter(None, urls)) else ""
                if is_its_page(text, e):
                    got.append({"url": row, "text": passages(text, e["title"]), "elsewhere": False, "own": True})
        out[e["id"]] = got
    return out, len(late)


def host_pages(events):
    """The Facebook and Instagram pages of the Events' hosts on the social list, each once; one set aside there (hidden,
    skip, mirror) is left out, as the social watch leaves it."""
    import social
    hosts = {e["place_entry_id"] for e in events if e.get("place_entry_id")}
    pages = [p for p in social.all_pages(registry.find_root()) if p["entry_id"] in hosts
             and p["kind"] in ("facebook", "instagram") and not (p.get("hidden") or p.get("skip") or p.get("mirror"))]
    return {social.canon(p["url"]): p for p in pages}


def saved_posts(tasks, by_url, now):
    """(the posts the social watch's own runs of the last READ_WITHIN read from these pages, the pages they read). A
    finished run's dataset costs nothing to read."""
    import social
    out, read = [], set()
    for name, t in tasks.items():
        m = re.fullmatch(r"bp-(?:busy(?:-\w+)?|weekly-\w+)-(facebook|instagram)", name)
        ran = (t.get("stats") or {}).get("lastRunStartedAt")
        if not m or ran and datetime.fromisoformat(ran.replace("Z", "+00:00")) < now - READ_WITHIN:
            continue
        for r in social.api("GET", f"/actor-tasks/{t['id']}/runs?desc=true&limit=9")["data"]["items"]:
            if r["status"] != "SUCCEEDED" or datetime.fromisoformat(r["startedAt"].replace("Z", "+00:00")) < now - READ_WITHIN:
                continue
            these = {u for u in social.run_pages(r["id"]) if u in by_url}
            if these:
                read |= these
                out += social.post_pages(m[1], social.items(r["defaultDatasetId"]), {u: by_url[u] for u in these})[0]
    return out, read


def host_posts(events, now=None, fresh=False):
    """(the newest posts of the Events' hosts' Facebook and Instagram pages as social.post_pages lays them out, what
    was paid in USD, how many pages came from the social watch's reads, how many were read for this). A page the watch
    read in the last READ_WITHIN comes from its run; every other one gets one paid run of `bp-times-<kind>` (made the
    first time) back PAID_BACK, POSTS_READ posts a page, capped at POSTS_CAP. `fresh` (the noon check): every page is
    read for pay, back FRESH_BACK, since a post this morning is newer than any read the watch saved. Each run starts without waiting (a call
    that waits can be retried into a second paid run: what-not-to-try 2026-10-05), then is waited on, 5 minutes at most."""
    import social
    now = now or datetime.now(timezone.utc)
    by_url = host_pages(events)
    if not by_url:
        return [], 0.0, 0, 0
    tasks = social.by_name("/actor-tasks")
    out, read = ([], set()) if fresh else saved_posts(tasks, by_url, now)
    unread = {u: p for u, p in by_url.items() if u not in read}
    runs = []
    for kind in ("facebook", "instagram"):
        urls = [p["url"] for p in unread.values() if p["kind"] == kind]
        if not urls:
            continue
        actor, name = social.ACTORS[("busy", kind)][0], f"bp-times-{kind}"
        task = tasks.get(name)
        tid = (task["id"] if task and social.on_actor(task, actor)
               else social.put_task(tasks, name, actor, {"options": {"timeoutSecs": 300}}))
        back = FRESH_BACK if fresh else PAID_BACK
        body = dict(social.actor_input(kind, urls, (now - back).strftime("%Y-%m-%dT%H:%M:%S")), resultsLimit=POSTS_READ)
        runs.append((kind, social.api("POST", f"/actor-tasks/{tid}/runs?waitForFinish=0&maxTotalChargeUsd={POSTS_CAP:.2f}",
                                      body)["data"]))
    cost, stop = 0.0, monotonic() + 300
    for kind, r in runs:
        while r["status"] not in social.DONE and monotonic() < stop:
            r = social.api("GET", f"/actor-runs/{r['id']}?waitForFinish=30")["data"]
        r = social.api("GET", f"/actor-runs/{r['id']}")["data"]  # read again: the cost settles after the run ends
        cost += float(r.get("usageTotalUsd") or 0)
        if r["status"] == "SUCCEEDED":
            out += social.post_pages(kind, social.items(r["defaultDatasetId"]), unread)[0]
        else:
            print(f"[parts] the paid {kind} read of the hosts' pages ended {r['status']}")
    return out, cost, len(read), len(unread)


def prepare(folder, db, today, read=polite, cap=None, minutes=FETCH_MINUTES, posts=None, sunday=None, shows=False,
            raw=raw_page):
    """Lays out the helpers' batch and found.json (the Events sent, by key, the step's line for the report, and on
    Sundays last week's lines to follow up). `posts` (host_posts, or a fake) reads the hosts' newest posts: for this
    morning's new Events, and on Sundays (`sunday`, else today's weekday) for every Event in the next SWEEP_DAYS. The
    new and followed-up Events go first, NEW_MAX at most; then those whose pages state another time, `cap` at most.
    `shows` (the noon check): only the shows starting by tomorrow, every one's hosts' posts read (posts reads them fresh),
    no new Events and no follow-up."""
    sunday = not shows and (today.weekday() == SWEEP_DAY if sunday is None else sunday)
    cap = cap if cap is not None else SWEEP_MAX if sunday else MAX
    for name in READINGS:  # an earlier prepare's answers: their keys were other Events'
        (folder.parent / name).unlink(missing_ok=True)
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    folder.mkdir(parents=True, exist_ok=True)
    try:
        db.rest("GET", "event_parts?select=id&limit=1")  # not applied yet: the morning goes on without this step
        days = SHOW_DAYS if shows else SWEEP_DAYS if sunday else LOOKAHEAD
        listed = candidates(db, today, days)
        if shows:
            listed = [e for e in listed if is_show(e) and e["starts"].date() <= today + timedelta(SHOW_DAYS)]
        new = [] if shows else new_events(db, today)
        listed = sorted({e["id"]: e for e in listed + new}.values(), key=lambda e: e["starts"])
        new = {e["id"] for e in new}
        again = last_week(db, today) if sunday else {"fixed": {}, "disagree": {}}
        followed = set(again["fixed"]) | set(again["disagree"])
        checked = [e for e in listed if shows or sunday or e["id"] in new]
        began = monotonic()
        got, cost, saved, paid = posts(checked) if posts and checked else ([], 0.0, 0, 0)
        if got:  # the posts' minutes come out of the fetches'
            minutes = max(1, minutes - (monotonic() - began) / 60)
        pages, late = pages_of(db, listed, read, minutes, got, raw) if listed else ({}, 0)
    except DbError as e:
        print(f"[parts] skipped: {' '.join(str(e).split())[:150]}")
        return []
    own = lambda e: [p for p in pages.get(e["id"]) or [] if p["url"] != e.get("source_url") and not p.get("own")]
    first = [e for e in listed if e["id"] in followed or e["id"] in new and own(e)][:NEW_MAX]
    passed = [e for e in listed if e not in first and more_times(e, pages.get(e["id"]))]
    events = first + passed[:cap]
    said = ((f"{len(listed)} shows today or tomorrow" if shows else f"{len(listed)} Events running or within {days} days")
            + (f", {len(new)} of them new this morning" if new else "")
            + (f", their hosts' newest posts: {len(got)} ({saved} pages from the social watch's reads, {paid} read for "
               f"${cost:.3f})" if posts and checked else "")
            + f", {len(passed)} with a time besides their own start and end, {len(events)} sent to the helpers"
            + (f" ({len(first)} new or followed up)" if first else "")
            + f", {len(passed) - len(passed[:cap])} left by the cap for {'next Sunday' if sunday else 'tomorrow'}"
            + (f"; {late} pages not fetched in {minutes:.0f} minutes, tried tomorrow" if late else ""))
    found = {}
    lines = []
    for i, e in enumerate(events, 1):
        key = f"p{i}"
        show = is_show(e)
        found[key] = {"id": e["id"], "title": e["title"], "starts": e["starts"].isoformat(), "ends": e["ends"].isoformat(),
                      "location": e.get("location"), "place_entry_id": e.get("place_entry_id"), "show": show,
                      "source_url": e.get("source_url"), "source_uid": e.get("source_uid"),
                      "source_name": e.get("source_name"),
                      "elsewhere": [p["url"] for p in pages[e["id"]] if p.get("elsewhere")],
                      "all_day": bool(e.get("all_day")), "end_at": e.get("end_at"),
                      "posts": {p["url"]: {"name": p["name"], "words": p.get("words") or ""} for p in got
                                if p.get("entry_id") == e.get("place_entry_id")}}
        # A show's day counts from its start: a 1:30 PM show is a part of the concert listed at 7 PM.
        frm = datetime.combine(e["starts"].date(), time(0)) if show else e["starts"]
        shown = f"{e['starts'].date()}, all day" if e.get("all_day") else f"{e['starts'].date()} {clock(e['starts'].time())}"
        lines.append(json.dumps({"event": key, "title": e["title"], "listed": shown, "from": frm.isoformat(),
                                 "to": e["ends"].isoformat(), "place": e.get("location") or "",
                                 "pages": [{"url": p["url"], "text": p["text"]} for p in pages[e["id"]]]},
                                ensure_ascii=False))
    (folder / "found.json.new").write_text(json.dumps({"today": str(today), "sunday": sunday, "shows": shows, "again": again,
                                                      "events": found,
                                                      "line": f"- Parts: {said}"}, indent=1, ensure_ascii=False))
    (folder / "found.json.new").replace(folder / "found.json")  # whole or not at all
    if lines:
        (folder / "batch.txt").write_text("\n".join(lines) + "\n")
    print(f"[parts] {said}" + (f" ({folder / 'batch.txt'})" if lines else ""))
    return events


# --- Keep -------------------------------------------------------------------------------------------------------

def answers_in(text):
    """The helper's JSON lines, by Event key; a line that isn't one is skipped."""
    out = {}
    for a in json_lines(text):
        if isinstance(a.get("event"), str):
            out.setdefault(a["event"], []).append(a)
    return out


def silence(path):
    """Why a helper's answer file is no answer, or "" when it is one: it ends with DONE or holds an Event's line. "No
    parts" used to be an empty answer, so a helper that found none looked like one that never answered."""
    if not path.exists():
        return "missing"
    text = path.read_text()
    if not text.strip():
        return "empty"
    got = list(json_lines(text))
    return "" if DONE in got or any(isinstance(a.get("event"), str) for a in got) else "no answer lines"


def take_down(part):
    """The migration line that takes a wrong part down: a migration takes no bound values, so each is quoted as a SQL
    literal and cast to its column's type."""
    q = lambda v: "'" + str(v).replace("'", "''") + "'"
    return (f"delete from public.event_parts where event_id = {q(part['event_id'])}::uuid"
            f" and starts_at = {q(part['starts_at'])}::timestamptz and title = {q(part['title'])};")


def clock(t):
    """A time as club_events.start_time writes it: "1:30 PM", "7 PM"."""
    return t.strftime("%-I:%M %p").replace(":00 ", " ")


def whens(answers, e):
    """{(day, start): the line} of one helper's `when` lines whose quote states that start, gives that day (its date;
    or, for the card's own day, what day_pinned takes) and names the Event (two of its title's words): a calendar's bare
    "Tuesday, December 22, 7:00 PM" or a club's "2nd and 4th Thursday at 6pm" is no proof it is this Event's (the
    2026-12-07 dry run). A quote from another host's page (prepare's `elsewhere`: the hall the Event meets in) names the
    Event's host too: the Legion's "Monthly Membership Meeting 12/22/26" moved the Rod and Gun Club's (backlog 69). A
    line that falls short is kept under None, so it still makes a Times disagree line."""
    out, want, host = {}, words(e["title"]), words(e.get("source_name"), PLACE_STOP | {"joe", "club", "group"})
    away = {u if SOCIAL.search(u) else site(u) for u in e.get("elsewhere") or ()}  # a post exactly, a site whole
    for x in (x for x in answers if x.get("when")):
        try:
            day = date.fromisoformat(str(x.get("when"))[:10])
        except ValueError:
            day = None
        start, quote = parse_clock(x.get("start")), x.get("quote")
        proved = (day and start and start in times_in(quote) and len(want & words(quote)) >= min(2, len(want))
                  and ((day.month, day.day) in days_in(quote) or day == e["listed"].date() and day_pinned(day, quote, e))
                  and ((x.get("page") if SOCIAL.search(x.get("page") or "") else site(x.get("page"))) not in away or len(host & words(quote)) >= min(2, len(host))))
        out.setdefault((day, start) if proved else (None, (day, start)), x)
    return out


def at(day, start):
    return f"{day} {clock(start)}"


def new_time(e, a, b, record=None):
    """(the fix, a "Times disagree" line) from the two helpers' `when` lines. Both give the one same day and start, not
    the card's: the fix. One alone, or two that differ: the line, no fix. An all-day card is never given a time: the
    line. The card's own time is no news. `record` gets the settle's split row."""
    wa, wb = whens(a, e), whens(b, e)
    card = (e["listed"].date(), e["listed"].time())
    wa, wb = ({k: v for k, v in w.items() if e.get("all_day") or k != card} for w in (wa, wb))
    if not wa and not wb:
        return None, None
    same = agree("Which day and start do the host's newest words give it?", e["id"],
                 [lambda q, i, w=w: frozenset(w) for w in (wa, wb)], settle="same",  # both the same times, or False
                 agent="event parts time", record=record)
    if same and len(same) == 1 and None not in next(iter(same)) and not e.get("all_day"):
        (day, start), = same
        return {"day": day, "start": start, "page": wa[(day, start)].get("page") or "",
                "quote": str(wa[(day, start)].get("quote")).strip()}, None
    keys = set(wa) | set(wb)
    said = " or ".join(sorted({at(*k) if k[0] else at(*k[1]) if all(k[1]) else "another time" for k in keys}))
    why = ("" if wa and wb else ", one helper only") + (", its quote not naming this Event's day, time and title"
                                                         if any(k[0] is None for k in keys) else "")
    return None, disagree_line(e, f"the host's words say {said}{why}")


def disagree_line(e, why):
    card = f"{e['listed'].date()}, all day" if e.get("all_day") else at(e["listed"].date(), e["listed"].time())
    return f"- Times disagree: {e['title']} (Event {e['id']}): the card says {card}; {why}; the card stays until both helpers agree"


def by_listing(db, e, settle=main_source.settle):
    """(a fix or None, a settled line or None) from the Event's own listing on its host's page: its day and start win
    (Jesse, 2026-12-09: "go closest to main source"). None when no listing answers: the Times disagree line stays."""
    row = {"title": e["title"], "event_date": e["listed"].date().isoformat(), "start_time": clock(e["listed"].time()),
           "end_at": e.get("end_at"), "location": e.get("location"), "all_day": e.get("all_day"),
           "source_url": e.get("source_url"), "source_uid": e.get("source_uid")}
    feeds = main_source.bound_feeds(db) if str(e.get("source_uid") or "").startswith("bound:") else ()
    got = settle(row, {"event_date", "start_time"}, feeds=feeds)
    if not got:
        return None
    change, page = got
    if {"event_date", "start_time"} & set(change):
        return {"day": date.fromisoformat(change.get("event_date", row["event_date"])),
                "start": parse_clock(change.get("start_time", row["start_time"])), "page": page,
                "quote": "its host's own listing"}, None
    return None, (f"- Times settled: {e['title']} (Event {e['id']}): the card's {at(e['listed'].date(), e['listed'].time())} "
                  f"is its host's own listing's ({page}); no question")


def fix_body(e, fix):
    """The club_events change for a fix: its day and start, its end moved the same days (none once it would end before
    it starts). Whether it is a move is the time rule's (main_source.time_rule: a card's old show still playing is none)."""
    body = {"event_date": fix["day"].isoformat(), "start_time": clock(fix["start"])}
    if e.get("end_at"):
        end = datetime.fromisoformat(str(e["end_at"])) + (fix["day"] - e["listed"].date())
        body["end_at"] = end.isoformat() if end > datetime.combine(fix["day"], fix["start"], LOCAL) else None
    return body


def card_of(e):
    """The Event as the time rule reads it."""
    return {"id": e["id"], "title": e["title"], "source_name": e.get("source_name"), "all_day": e.get("all_day"),
            "event_date": e["listed"].date().isoformat(), "start_time": clock(e["listed"].time())}


def follow_up(db, again, now, today, dry_run, settle=main_source.settle):
    """Last week's lines again (Sundays). A fix: held, closed; made again this week from the host's words; or came undone
    (the card back where it was), made again from last week's agreed time unless this week's helpers disagree or the
    host's own listing gives the card's time (its reader put it back: backlog 69, another group's meeting). A Times
    disagree line: settled (both helpers agree with the card now, or a fix), closed; still disagreeing (this week's line
    above); or not read again, carried on as a line of its own so next Sunday follows it. An Event over or gone: closed."""
    ids = list(dict.fromkeys(list(again["fixed"]) + list(again["disagree"])))
    if not ids:
        return []
    rows = {r["id"]: r for r in db.rest("GET", "club_events?select=id,status,title,event_date,start_time,cancelled_at,"
                                               "end_at,all_day,location,source_url,source_uid,source_name"
                                               f"&id=in.({','.join(ids)})") or []}
    gone = lambda r: not r or r.get("status") != "approved" or r.get("cancelled_at") or str(r["event_date"])[:10] < str(today)
    dry = " (dry run: nothing written)" if dry_run else ""
    out = []
    for i, f in again["fixed"].items():
        r, title = rows.get(i), f["title"]
        if gone(r):
            out.append(f"- Follow-up: {title}: last week's time fix closed, the Event is over or out of the app")
        elif i in now["fixed"]:
            out.append(f"- Follow-up: {title}: last week's time fix, made again this week from the host's words (above)")
        elif (str(r["event_date"])[:10], parse_clock(r["start_time"])) == (f["day"], parse_clock(f["start"])):
            out.append(f"- Follow-up: {title}: last week's time fix held ({f['day']} {f['start']}); closed")
        elif i in now["disagree"]:
            out.append(f"- Follow-up: {title}: last week's time fix came undone ({str(r['event_date'])[:10]} "
                       f"{r['start_time']}) and the host's words disagree now (above); left as it is")
        elif i in now["read"]:
            out.append(f"- Follow-up: {title}: last week's time fix came undone, and this week's read finds no other "
                       f"time than the card's {str(r['event_date'])[:10]} {r['start_time']}; closed")
        elif r.get("source_url") and (got := by_listing(db, {**r, "listed": datetime.combine(
                date.fromisoformat(str(r["event_date"])[:10]), parse_clock(r["start_time"]) or time(0))}, settle)) \
                and got[0] is None:
            out.append(f"- Follow-up: {title}: last week's time fix came undone, and its host's own listing gives the "
                       f"card's {str(r['event_date'])[:10]} {r['start_time']} ({r['source_url']}); closed")
        else:
            # Not a new post: last week's fix, under its own finder, yields to a post its host made since (made=).
            by = f.get("by", main_source.BY_POST)
            body, no = main_source.time_rule(db, r, {"event_date": f["day"], "start_time": f["start"]}, by, made=f.get("on"))
            if not no and not dry_run:
                got = main_source.write_time(db, r, body, by, f"Time fixed again, last week's: {f['day']} {f['start']}")
                no = None if got == "fixed" else f"the database left it ({got})"
            if no:
                out.append(f"- Follow-up: {title}: last week's time fix came undone; not made again: {no}")
                continue
            out.append(f"- Time fixed again: {title} (Event {i}): {str(r['event_date'])[:10]} {r['start_time']} to "
                       f"{f['day']} {f['start']}, last week's fix came undone{dry}")
    for i, title in again["disagree"].items():
        r = rows.get(i)
        if gone(r):
            out.append(f"- Follow-up: {title}: last week's Times disagree closed, the Event is over or out of the app")
        elif i in now["disagree"]:
            out.append(f"- Follow-up: {title}: its times still disagree (this week's line above)")
        elif i in now["fixed"]:
            out.append(f"- Follow-up: {title}: last week's Times disagree settled by this week's fix (above); closed")
        elif i in now["read"]:
            out.append(f"- Follow-up: {title}: both helpers agree with the card now ({str(r['event_date'])[:10]} "
                       f"{r['start_time']}); closed")
        else:
            out.append(f"- Times disagree: {title} (Event {i}): not read again this week, no page of its host to read; "
                       f"still open")
    return out


def keep(run_, dry_run=False):
    """Each Event both helpers answered for gets its parts replaced; one report line per part, after prepare's line. Kept as the step's
    lines, so a finish run again neither writes nor reports twice. Anything that breaks is one line."""
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[morning] event parts failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run_, dry_run):
    folder = run_.folder / "parts"
    if not (folder / "found.json").exists():
        return []
    done = run_.part(f"parts/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    found = json.loads((folder / "found.json").read_text())
    events, head = found["events"], [found["line"]] if found.get("line") else []
    files = [run_.folder / n for n in READINGS]
    silent = [f"{f.name}: {silence(f)}" for f in files if silence(f)]
    if events and silent:
        lines = head + [f"- Parts of Events: a helper gave no answers ({'; '.join(silent)}); tried again tomorrow"]
        done.save(lines)
        return lines
    readings = [answers_in(f.read_text()) for f in files]
    put, left, splits = [], [], []
    now = {"fixed": set(), "disagree": set(), "read": set()}
    for key, e in events.items():
        e = {**e, "starts": datetime.fromisoformat(e["starts"]), "ends": datetime.fromisoformat(e["ends"])}
        e["listed"] = e["starts"]
        if e.get("show"):  # a show's parts count from the start of its first day: its 1:30 PM show is a part of 7 PM's
            e["starts"] = datetime.combine(e["starts"].date(), time(0))
        listed = run_.db.rest("GET", f"club_events?select=id,event_date,start_time,location,place_entry_id,title&status=eq.approved"
                                     f"&event_date=gte.{e['starts'].date()}&event_date=lte.{e['ends'].date()}"
                                     f"&id=neq.{e['id']}") or []
        a, b = readings[0].get(key, []), readings[1].get(key, [])
        fix, disagree = new_time(e, a, b, splits.append)
        a, b = [x for x in a if not x.get("when")], [x for x in b if not x.get("when")]
        now["read"].add(e["id"])
        kept, why, parts = [], [], bool(a) == bool(b)
        if parts:
            kept, why = judge(e, a, b, listed, splits.append)
            alone = [w for w in why if w.startswith("only one helper")]
            if e.get("show") and alone and not disagree:
                disagree = disagree_line(e, "; ".join(alone))
        else:  # one names parts, the other none: no agreement either way
            left.append(f"- No change: {e['title']}: one helper named parts, the other none; its parts left as they were")
            if e.get("show") and not disagree:
                disagree = disagree_line(e, "one helper named its shows, the other none")
        # Every new day or start goes through the one time rule (main_source.time_rule, agent-architecture 20): a saved
        # show is never dropped (the 2026-12-07 dry run would have put the Prep back at 7 PM), no move makes a copy.
        by, body = main_source.BY_POST, None
        if fix:
            body, no = main_source.time_rule(run_.db, card_of(e), fix_body(e, fix), by, [p["starts_at"] for p in kept])
            if no:
                disagree = disagree_line(e, f"the host's words say {at(fix['day'], fix['start'])} (\"{fix['quote'][:120]}\"), but {no}")
                fix = None
        if disagree and not fix:  # the host's own listing settles it first (watch-every-place 65), through the rule too
            settled = by_listing(run_.db, e)
            if settled and settled[0]:
                by = main_source.BY_LISTING
                body, no = main_source.time_rule(run_.db, card_of(e), fix_body(e, settled[0]), by, [p["starts_at"] for p in kept])
                if no:
                    left.append(f"- Times not settled: {e['title']} (Event {e['id']}): its host's own listing gives "
                                f"{at(settled[0]['day'], settled[0]['start'])}, but {no}")
                else:
                    fix, disagree = settled[0], None
            elif settled:
                disagree = None
                left.append(settled[1])
        quoted = [p["source_url"] for p in kept] + ([fix["page"]] if fix else [])
        posts = {u: e["posts"][u] for u in quoted if u in (e.get("posts") or {})}
        if not dry_run:
            # The new parts first, then the old ones away: a write that fails leaves the Event its old parts.
            stamp = datetime.now(timezone.utc).isoformat()
            if kept:
                run_.db.rest("POST", "event_parts?on_conflict=event_id,starts_at,title",
                             [{**p, "found_at": stamp} for p in kept], prefer="resolution=merge-duplicates,return=minimal")
            if posts:  # the post a kept part or fix quotes, saved as the host's words: later mornings read it in its place
                run_.db.rest("POST", "event_mentions?on_conflict=event_id,source_name,source_url",
                             [{"event_id": e["id"], "source_name": w["name"], "source_url": u, "trust": "official",
                               "sure": True, "host_words": w["words"]} for u, w in posts.items()],
                             prefer="resolution=merge-duplicates,return=minimal")
            # A saved part goes only when the page or post it came from, read again by both helpers, no longer gives it
            # (the host's newer words): a read that lacks it keeps it (the Prep's 1:30 PM show, agent-architecture 20).
            for url in dict.fromkeys(p["source_url"] for p in kept):
                run_.db.rest("DELETE", f"event_parts?event_id=eq.{urllib.parse.quote(e['id'])}"
                                       f"&found_at=lt.{urllib.parse.quote(stamp)}&source_url=eq.{urllib.parse.quote(url, safe='')}",
                             prefer="return=minimal")
            if fix:  # stamped (backlog 55): the next re-read keeps it while its source still says the old time
                done_ = main_source.write_time(run_.db, card_of(e), body, by, f"Time fixed from {fix['page']}: \"{fix['quote']}\"")
                if done_ != "fixed":
                    left.append(f"- Time not fixed: {e['title']} (Event {e['id']}): the database left it ({done_}): "
                                f"a neighbour's, a Group's or a game's Event")
                    fix = None
        dry = " (dry run: nothing written)" if dry_run else ""
        for p in kept:
            put.append(f"- Part: {e['title']}: {p['title']}, {p['starts_at'][:16].replace('T', ' ')}"
                       + (f" (the listed Event {p['same_as']})" if p["same_as"] else "")
                       + f", from {p['source_url']}: \"{p['source_line']}\". Wrong? Take it down with a migration: {take_down(p)}"
                       + dry)
        if fix:
            now["fixed"].add(e["id"])
            left.append(f"- Time fixed: {e['title']} (Event {e['id']}): {at(e['listed'].date(), e['listed'].time())} to "
                        f"{at(fix['day'], fix['start'])}, from {fix['page']}: \"{fix['quote']}\"{dry}")
        if posts:
            left.append(f"- Host's words kept with {len(posts)} mention{'s' * (len(posts) > 1)} of {e['title']}{dry}")
        if disagree:
            now["disagree"].add(e["id"])
            left.append(disagree)
        left += [f"- No part: {e['title']}: {w}" for w in why]
    if found.get("sunday"):
        left += follow_up(run_.db, found.get("again") or {"fixed": {}, "disagree": {}}, now,
                          date.fromisoformat(found["today"]), dry_run)
    found_none = [] if put or left or not events else [f"- Parts of Events: none found in {len(events)} Events both helpers read"]
    lines = head + ([f"- Parts of Events: {len(put)}"] + put if put else []) + left + found_none
    if not dry_run:
        record_rest(run_.db, splits)
    done.save(lines)
    return lines


def noon_report(run_, lines, dry_run=False):
    """The noon check's lines, added to today's morning report (morning_reports), so Jesse reads them there and next
    Sunday's follow-up finds its "Time fixed" and "Times disagree" lines. Once a day: a keep run again adds nothing."""
    done = run_.part(f"parts/noon-reported{'-dry-run' if dry_run else ''}.json")
    if done.saved or not lines:
        return []
    row = run_.db.rest("GET", f"morning_reports?select=report&day=eq.{run_.today}") or []
    if not row:
        return ["[parts] no morning report today to add the noon show check's lines to"]
    if not dry_run:
        run_.db.rest("PATCH", f"morning_reports?day=eq.{run_.today}",
                     {"report": f"{row[0]['report']}\n\nNoon show check\n" + "\n".join(lines)}, prefer="return=minimal")
    done.save(True)
    return [f"[parts] the noon show check's lines added to today's morning report{' (dry run: nothing written)' if dry_run else ''}"]


def selftest():
    checks = []
    ok = lambda good, why: checks.append((bool(good), why))

    show = {"id": "e1", "title": "Emily Sheehan Drawings Exhibition", "starts": datetime(2026, 10, 28),
            "ends": datetime(2026, 12, 15), "location": "Gorecki Gallery", "place_entry_id": "arts-benedicta-center"}

    def part(title, day, start, quote, end="", page="https://csbsju.edu/show"):
        return {"event": "p1", "title": title, "day": day, "start": start, "end": end, "page": page, "quote": quote}

    talk = part("Artist talk", "2026-11-12", "3 PM", "Artist talk with Emily Sheehan, Thursday Nov. 12 at 3 PM")
    kept, _ = judge(show, [talk], [dict(talk, title="Artist Talk")])
    ok(len(kept) == 1 and kept[0]["title"] == "Artist talk" and kept[0]["starts_at"] == "2026-11-12T15:00:00-06:00"
       and kept[0]["ends_at"] is None and kept[0]["source_line"] == talk["quote"] and kept[0]["event_id"] == "e1",
       f"a stated 'Artist talk 3 PM' both helpers found becomes a part: {kept}")

    vague = part("Afternoon activities", "2026-11-12", "2 PM", "Join us for afternoon activities in the gallery")
    kept, left = judge(show, [vague], [vague])
    ok(kept == [] and "no stated time" in left[0], f"'afternoon activities' with no time is no part: {left}")
    ok(times_in("Reception 5-7 p.m.") == {time(17), time(19)} and times_in("at noon") == {time(12)}
       and times_in("Room 101, 2026") == set(), "times the host wrote, and none from numbers that aren't times")
    ranged = part("Reception", "2026-11-12", "5 PM", "Closing reception 5-7 p.m. Thursday, Nov. 12", end="7 PM")
    ok(judge(show, [ranged], [ranged])[0][0]["ends_at"] == "2026-11-12T19:00:00-06:00", "the host's end wins")
    ok(judge(show, [ranged], [dict(ranged, end="")])[0][0]["ends_at"] is None, "an end the helpers don't agree on is none")
    talk_at_5 = part("Talk", "2026-11-12", "5 PM", "Talk at 5 PM, Thursday Nov. 12")
    ok(judge(show, [ranged], [talk_at_5, ranged])[0][0]["ends_at"] == "2026-11-12T19:00:00-06:00",
       "two parts at one start: each keeps the end both helpers gave it")
    ok(judge(show, [talk], [])[0] == [] and judge(show, [], [talk])[0] == [], "a part only one helper found is no part")
    late = part("Artist talk", "2026-12-20", "3 PM", "Artist talk Dec. 20 at 3 PM")
    ok(judge(show, [late], [late])[0] == [], "a part outside the Event's days is no part of it")

    # The part's day is the host's too: its words name the date, or a weekday the Event's days hold once, or the Event
    # has one day only. Never a guess.
    weekly = part("Artist talk", "2026-11-12", "3 PM", "Artist talk Thursday at 3 PM")
    ok(judge(show, [weekly], [weekly])[0] == [], "a weekday a 7-week show holds seven times doesn't pin the day")
    week = dict(show, starts=datetime(2026, 11, 9), ends=datetime(2026, 11, 16))
    ok(len(judge(week, [weekly], [weekly])[0]) == 1, "a weekday the Event's days hold once pins it")
    undated = part("Artist talk", "2026-11-12", "3 PM", "Artist talk at 3 PM")
    ok(judge(week, [undated], [undated])[0] == [], "no day in the host's words over several days: no part")
    market = dict(show, starts=datetime(2026, 11, 12, 8), ends=datetime(2026, 11, 13))
    ok(len(judge(market, [undated], [undated])[0]) == 1, "an Event of one day pins its parts' day")
    other = part("Artist talk", "2026-11-12", "3 PM", "Artist talk Friday, Nov. 13 at 3 PM")
    ok(judge(week, [other], [other])[0] == [], "the host's words naming another day: no part")
    ok(len(judge(show, [dict(talk, quote="Artist talk 11/12 at 3 PM")], [talk])[0]) == 1, "a date as 11/12 names the day")
    ok(take_down({"event_id": "e1", "starts_at": "2026-11-12T15:00:00-06:00", "title": "Rob's talk"})
       == "delete from public.event_parts where event_id = 'e1'::uuid and starts_at = '2026-11-12T15:00:00-06:00'::timestamptz"
          " and title = 'Rob''s talk';", "the take-down line quotes its values")

    gallery_talk = {"id": "e9", "title": "Emily Sheehan: Artist Talk", "event_date": "2026-11-12", "start_time": "3 PM",
                    "location": "Gorecki Gallery, CSB", "place_entry_id": "arts-benedicta-center"}
    elsewhere = dict(gallery_talk, id="e8", location="Pellegrene Auditorium", place_entry_id="sju")
    kept, _ = judge(show, [talk], [talk], [elsewhere, gallery_talk])
    ok(len(kept) == 1 and kept[0]["same_as"] == "e9",
       f"a part on the day, at the start and place of an Event already listed points at it, no double: {kept}")
    ok(judge(show, [talk], [talk], [elsewhere])[0][0]["same_as"] is None, "an Event at another place is another thing")
    ok(judge(show, [talk], [talk], [dict(gallery_talk, start_time="7 PM")])[0][0]["same_as"] is None,
       "an Event at another start is another thing")
    festival = dict(show, id="w1", title="JoeTown WinterWalk Festival", starts=datetime(2026, 12, 4, 16),
                    ends=datetime(2026, 12, 4, 20), location="Downtown", place_entry_id=None)
    lighting = part("Tree Lighting", "2026-12-04", "7 PM", "Tree Lighting at 7 pm on the Church of Saint Joseph lawn")
    harp = part("Harp Ensemble", "2026-12-04", "7 PM",
                "Harp Ensemble, 7 pm at Art & Heritage Place (Whitby Gift Shop), Saint Benedict's Monastery")
    listed = [{"id": "t1", "title": "WinterWalk Tree Lighting", "event_date": "2026-12-04", "start_time": "7 PM",
               "location": "Church of St. Joseph lawn", "place_entry_id": "church"},
              {"id": "r1", "title": "Advent Centering Prayer Retreat", "event_date": "2026-12-04", "start_time": "7 PM",
               "location": "Saint Benedict's Monastery", "place_entry_id": "sbm"}]
    kept, _ = judge(festival, [lighting, harp], [lighting, harp], listed)
    ok([(k["title"], k["same_as"]) for k in kept] == [("Tree Lighting", "t1"), ("Harp Ensemble", None)],
       f"a festival's part the host's words name as an Event already listed, title and place, points at it, though the "
       f"festival is 'Downtown'; one at the same start and another Event's place is still a part: {kept}")

    # prepare and keep, as the morning runs them
    import io
    import json
    import tempfile
    from contextlib import redirect_stdout
    from morning_run import FakeDb, Run
    from db import DbError
    today = date(2026, 11, 10)
    rows = [{"id": "e1", "title": "Emily Sheehan Drawings Exhibition", "event_date": "2026-10-28", "start_time": None,
             "end_at": "2026-12-15 06:00:00+00", "all_day": True, "location": "Gorecki Gallery",
             "place_entry_id": "arts-benedicta-center", "source_url": "https://www.facebook.com/csbsju/posts/x"},
            {"id": "e2", "title": "Reflection: Selected Works", "event_date": "2026-11-10", "start_time": "10 AM",
             "end_at": "2026-11-11 03:00:00+00", "all_day": False, "location": "Benedicta Arts Center",
             "place_entry_id": "arts-benedicta-center", "source_url": "https://my.csbsju.edu/public/events/2"},
            {"id": "e3", "title": "Festival of Cultures", "event_date": "2026-11-09", "start_time": None,
             "end_at": "2026-11-15 06:00:00+00", "all_day": True, "location": None, "place_entry_id": "csbsju-events",
             "source_url": "https://my.csbsju.edu/public/events/3"}]
    answers = {"event_parts": [], "club_events?select=id,title": rows,
               "event_mentions": [{"event_id": "e1", "source_url": "https://www.csbsju.edu/fine-arts/sheehan"}],
               "sources": [{"entry_id": "arts-benedicta-center", "url": "https://www.instagram.com/bac/"},
                           {"entry_id": "csbsju-events", "url": "https://my.csbsju.edu/feed"}],
               "club_events?select=id,event_date": [gallery_talk]}
    pages = {"https://www.csbsju.edu/fine-arts/sheehan": "Emily Sheehan drawings.\nArtist talk Thursday Nov. 12 at 3 PM.",
             "https://my.csbsju.edu/public/events/3": "Festival of Cultures week. Keynote Nov. 11 at 7 PM.",
             "https://my.csbsju.edu/feed": "Other event, 5 PM\n" * 3000 + "Festival of Cultures: dance night Nov. 13 at 8 PM\n" + "Other event\n" * 3000}
    read = lambda url: pages[url]
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, today, FakeDb(answers=answers))
        ok(keep(r) == [], "no parts step, no lines")
        got = prepare(folder / "parts", r.db, today, read)
        batch = [json.loads(l) for l in (folder / "parts" / "batch.txt").read_text().splitlines()]
        ok([b["title"] for b in batch] == ["Emily Sheehan Drawings Exhibition", "Festival of Cultures"] and len(got) == 2,
           f"only Events whose pages state a time besides their own are read (Reflection's page can't be read, its host's "
           f"is Instagram with no saved words): {[b['title'] for b in batch]}")
        ok([p["url"] for p in batch[0]["pages"]] == ["https://www.csbsju.edu/fine-arts/sheehan"],
           f"the Event's own pages and its host's are read, Facebook and Instagram not: {batch[0]['pages']}")
        feed = next(p["text"] for p in batch[1]["pages"] if p["url"].endswith("feed"))
        ok("dance night Nov. 13 at 8 PM" in feed and len(feed) < 3000, "a long host page keeps the passages naming the Event")

        a = [dict(talk, event="p1"), dict(vague, event="p1")]
        (folder / "parts.jsonl").write_text("\n".join(json.dumps(x) for x in a) + "\nnot json\n")
        (folder / "parts-2.jsonl").write_text(json.dumps(dict(talk, event="p1")) + "\n")
        r.db.calls.clear()
        lines = keep(r, dry_run=True)
        ok(not r.db.writes() and any("Artist talk" in l and "dry run" in l for l in lines), f"a dry run writes nothing: {lines}")
        r2 = Run(folder, today, FakeDb(answers=answers))
        lines = keep(r2)
        w = r2.db.writes("event_parts")
        ok([m for m, p, b in w] == ["POST", "DELETE"] and w[0][2][0]["same_as"] == "e9"
           and "event_id=eq.e1" in w[1][1] and "found_at=lt." in w[1][1] and "source_url=eq.https%3A%2F%2Fcsbsju.edu%2Fshow" in w[1][1],
           f"each Event read gets its new parts written, then the old ones from the page it read again taken away (a "
           f"failed write never empties it; two helpers finding none take nothing), a found one pointing at the listed Event: {w}")
        sent = [x for m, p, b in r2.db.calls if p == "rpc/record_two_check_splits" for x in b["p_rows"]]
        ok(sent and {x["agent"] for x in sent} <= {"event parts", "event parts time"}
           and all(x["item"].startswith("e") for x in sent), f"each part and time settled by Two-checks, the rows kept: {sent}")
        ok(lines[0].startswith("- Parts: 3 Events running or within 7 days, 2 with a time") and lines[1] == "- Parts of Events: 1"
           and any("Take it down" in l for l in lines), f"the report: {lines}")
        ok(keep(Run(folder, today, FakeDb(answers=answers))) == lines, "a finish run again neither writes nor reports twice")

    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, today, FakeDb(answers=answers))
        prepare(folder / "parts", r.db, today, read)
        (folder / "parts.jsonl").write_text(json.dumps(dict(talk, event="p1")) + "\n")
        r.db.calls.clear()
        ok(not keep(r) or not r.db.writes(), "a helper with no answers at all: nothing is replaced, tried tomorrow")

    # Agent-architecture 19: "No parts" was an empty answer, read as a helper that gave none (the noon check 11 days
    # of 12). Each helper now ends with DONE; an answer without it or any Event line is silence, an alarm.
    brief = (Path(__file__).resolve().parent.parent / "models" / "event-part.md").read_text()
    ok(json.dumps(DONE) in brief, f"event-part.md tells each helper to end its answer with {json.dumps(DONE)}")
    for first, second, want, why in (
            (json.dumps(DONE), json.dumps(DONE), "- Parts of Events: none found", "both helpers read and found nothing"),
            ("No parts found.", json.dumps(DONE), "a helper gave no answers (parts.jsonl: no answer lines)",
             "an answer of prose only"),
            (json.dumps(DONE), "", "a helper gave no answers (parts-2.jsonl: empty)", "an empty answer")):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "morning"
            r = Run(folder, today, FakeDb(answers=answers))
            prepare(folder / "parts", r.db, today, read)
            (folder / "parts.jsonl").write_text(first + "\n")
            (folder / "parts-2.jsonl").write_text(second + "\n")
            r.db.calls.clear()
            lines = keep(r)
            ok(any(want in l for l in lines) and ("no answers" not in want or not r.db.writes("event_parts"))
               and ("no answers" in want) != any(l.startswith("- Parts of Events: none found") for l in lines),
               f"{why}: {want}: {lines}")

    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, today, FakeDb(answers=answers))
        prepare(folder / "parts", r.db, today, read)
        (folder / "parts.jsonl").write_text(json.dumps(dict(talk, event="p1")) + "\n")
        (folder / "parts-2.jsonl").write_text(json.dumps(dict(talk, event="p2", title="Keynote")) + "\n")
        r.db.calls.clear()
        lines = keep(r)
        ok(not r.db.writes("event_parts") and any("left as they were" in l for l in lines),
           f"one helper names parts and the other none: that Event's parts are left as they were: {r.db.writes()} {lines}")

    # Every Event, not only long ones (event-schedule 01): the free check, the host's saved social words, the cap.
    walk = {"id": "w1", "title": "WinterWalk", "event_date": "2026-11-13", "start_time": "4 PM",
            "end_at": "2026-11-14 02:00:00+00", "all_day": False, "location": "Downtown St. Joseph",
            "place_entry_id": "joetown", "source_url": "https://www.facebook.com/events/1707823090962331/"}
    concert = dict(walk, id="w2", title="Choir Concert", place_entry_id="church", source_url="https://church.example/concert")
    fair = dict(walk, id="w3", title="Craft Fair", event_date="2026-11-12", end_at="2026-11-13 02:00:00+00",
                place_entry_id="hall", source_url="https://hall.example/fair")
    words = "WinterWalk is back downtown!\nSanta arrives 4:30 PM, tree lighting 7 PM"
    said = [{"event_id": "w1", "source_url": walk["source_url"], "host_words": words}]
    small = {"event_parts": [], "club_events?select=id,title": [walk, concert, fair], "club_events?select=id,event_date": [],
             "event_mentions": said, "sources": [{"entry_id": "joetown", "url": "https://www.instagram.com/joetown/"},
                                                 {"entry_id": "hall", "url": "https://hall.example/"}]}
    sites = {"https://church.example/concert": "Choir Concert, Friday Nov. 13, 4 – 8 PM",
             "https://hall.example/fair": "Craft Fair Nov. 12, 4-8 PM", "https://hall.example/": "Craft Fair Nov. 12, 4-8 PM\nBingo Nov. 12 at 6 PM"}
    asked = []
    fetch = lambda url: asked.append(url) or sites[url]
    ok(more_times(dict(walk, starts=datetime(2026, 11, 13, 16), ends=datetime(2026, 11, 13, 20)),
                  [{"url": walk["source_url"], "text": words}])
       and not more_times(dict(walk, starts=datetime(2026, 11, 13, 16), ends=datetime(2026, 11, 13, 20)),
                          [{"text": sites["https://church.example/concert"]}]),
       "a 4-hour Event with 'Santa arrives 4:30 PM, tree lighting 7 PM' passes the check; '4 – 8 PM' alone does not")
    raffle = dict(walk, title="Meat Raffle Wednesday", starts=datetime(2026, 12, 23, 17, 30), ends=datetime(2026, 12, 24))
    when = "When: Wednesday, December 23, 2026 at 5:30 PM – 8:30 PM CST\n\nMeat raffle, $2 tickets."
    ok(not more_times(raffle, [{"url": walk["source_url"], "text": own_words(when)}])
       and own_words("When: Saturday at 10 AM") == "" and own_words(words) == words,
       "a Facebook event's own When line is not a part, though the card shows no end (backlog 96)")
    late_walk = dict(walk, starts=datetime(2026, 11, 13, 16), ends=datetime(2026, 11, 13, 20))
    shop = "Open 10 AM - 6 PM daily\n\n\n\n\n\nWinterWalk Friday 4 - 8 PM"
    ok(not more_times(late_walk, [{"url": "https://shop.example/", "text": shop}])
       and more_times(late_walk, [{"url": "https://shop.example/", "text": shop + "\nWinterWalk carolers 5:30 PM"}]),
       "on another page only a time near the Event's name counts: the shop's hours don't, its carolers line does")
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, today, FakeDb(answers=small))
        out = io.StringIO()
        with redirect_stdout(out):
            got = prepare(folder / "parts", r.db, today, fetch)
        batch = [json.loads(l) for l in (folder / "parts" / "batch.txt").read_text().splitlines()]
        ok([b["title"] for b in batch] == ["Craft Fair", "WinterWalk"] and [e["id"] for e in got] == ["w3", "w1"],
           f"the Events with a time besides their own go, the soonest first; the concert's '4 – 8 PM' writes no batch: {batch}")
        ok(batch[1]["pages"] == [{"url": walk["source_url"], "text": words}] and not any("facebook" in u for u in asked),
           f"the host's saved Facebook words reach the batch, and Facebook is never fetched: {batch[1]['pages']} {asked}")
        ok(len(asked) == len(set(asked)), f"each page is fetched once: {asked}")
        ok("[parts] 3 Events running or within 7 days, 2 with a time besides their own start and end, 2 sent to the "
           "helpers, 0 left by the cap for tomorrow" in out.getvalue(), f"the step's line: {out.getvalue()}")
        santa = {"event": "p2", "title": "Santa arrives", "day": "2026-11-13", "start": "4:30 PM", "end": "",
                 "page": walk["source_url"], "quote": "Santa arrives 4:30 PM, tree lighting 7 PM"}
        tree = dict(santa, title="Tree lighting", start="7 PM")
        bingo = {"event": "p1", "title": "Bingo", "day": "2026-11-12", "start": "6 PM", "end": "",
                 "page": "https://hall.example/", "quote": "Bingo Nov. 12 at 6 PM"}
        (folder / "parts.jsonl").write_text("\n".join(json.dumps(x) for x in (santa, tree, bingo)) + "\n")
        (folder / "parts-2.jsonl").write_text("\n".join(json.dumps(x) for x in (santa, tree)) + "\n")
        r.db.calls.clear()
        lines = keep(r)
        w = r.db.writes("event_parts")
        ok([m for m, _, _ in w] == ["POST", "DELETE"] and [p["title"] for p in w[0][2]] == ["Santa arrives", "Tree lighting"]
           and w[0][2][0]["starts_at"] == "2026-11-13T16:30:00-06:00" and "event_id=eq.w1" in w[1][1],
           f"WinterWalk gets its parts from its host's Facebook words: {w}")
        ok(not any("Bingo" in str(x) for x in w) and any("Craft Fair" in l and "left as they were" in l for l in lines),
           f"another Event's time on the host's page makes no part: the helpers' agreement still rules: {lines}")
        ok(lines[0].startswith("- Parts: 3 Events") and lines[1] == "- Parts of Events: 2", f"the report carries the line: {lines}")

    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        out = io.StringIO()
        with redirect_stdout(out):
            got = prepare(folder / "parts", FakeDb(answers=small), today, fetch, cap=1)
        found = json.loads((folder / "parts" / "found.json").read_text())
        ok([e["id"] for e in got] == ["w3"] and found["line"] == "- Parts: 3 Events running or within 7 days, 2 with a time "
           "besides their own start and end, 1 sent to the helpers, 1 left by the cap for tomorrow",
           f"the cap sends the soonest and reports the rest: {got} {found['line']}")

    def no_column(method, path, body):
        if "host_words" in path:
            raise DbError("GET", path, 400, '{"code":"42703","message":"column event_mentions.host_words does not exist"}')
        return [{"event_id": "w1", "source_url": walk["source_url"]}]
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        with redirect_stdout(io.StringIO()):
            got = prepare(folder / "parts", FakeDb(answers=dict(small, event_mentions=no_column)), today, fetch)
        ok([e["id"] for e in got] == ["w3"], f"before the words' column is live the step still runs, on the links alone: {got}")

    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        asked.clear()
        with redirect_stdout(io.StringIO()):
            got = prepare(folder / "parts", FakeDb(answers=small), today, fetch, minutes=0)
        line = json.loads((folder / "parts" / "found.json").read_text())["line"]
        ok([e["id"] for e in got] == ["w1"] and not asked and line.endswith("; 3 pages not fetched in 0 minutes, tried tomorrow"),
           f"past its minutes the step fetches no more pages, says how many, and the saved words still count: {got} {line}")

    def broken(method, path, body):
        raise DbError("GET", path, 404, '{"message":"relation public.event_parts does not exist"}')
    with tempfile.TemporaryDirectory() as tmp:
        ok(prepare(Path(tmp) / "parts", FakeDb(answers={"event_parts": broken}), today, read) == [],
           "a database without the table skips the step: nothing is read, no helper runs")

    # event-schedule 04: St. John's Prep's Christmas concert was listed at 7 PM; its 1:30 PM show was only in a Facebook
    # post at 10 AM on its day. The noon check of today's and tomorrow's shows reads it among its host's newest posts:
    # it makes two parts, and the card starts at 1:30 PM.
    prep = {"id": "c1", "title": "Upper School Christmas Concert", "what": "Concert", "event_date": "2026-12-07",
            "start_time": "7 PM", "end_at": None, "all_day": False, "location": "Great Hall",
            "place_entry_id": "st-johns-prep", "source_url": "https://sjprep.net/concert"}
    bingo = dict(prep, id="c2", title="Bingo Night", what="Bingo", place_entry_id="legion", source_url="https://legion.example/")
    post = {"url": "https://www.facebook.com/SaintJohnsPrepMN/posts/pfbid0", "entry_id": "st-johns-prep",
            "name": "St. John's Prep", "words": "This afternoon & tonight: Join us for our annual upper school Christmas "
            "Concert on December 7 at 1:30pm 7:00pm.",
            "text": "St. John's Prep posted this on Facebook on Monday, December 7:\n\nThis afternoon & tonight: Join us for "
                    "our annual upper school Christmas Concert on December 7 at 1:30pm 7:00pm."}
    asked_posts = []
    fake_posts = lambda evs: asked_posts.append(sorted(e["id"] for e in evs)) or ([post], 0.0036, 3, 1)
    on_day = {"event_parts": [], "club_events?select=id,title": [prep, bingo], "event_mentions": [],
              "sources": [], "club_events?select=id,event_date": [], "rpc/feed_judge": "fixed"}
    site = {"https://sjprep.net/concert": "Christmas Concert, December 7 at 7:00pm", "https://legion.example/": "Bingo 6 PM, 8 PM"}
    ok(is_show(prep) and not is_show(bingo) and not is_show({"what": "Playgroup"}) and is_show({"title": "Fall Play"}),
       "a concert and a play are shows; bingo and a playgroup are not")
    ok(all(is_show({"what": w}) for w in ("Show", "Comedy show", "Drumline show"))
       and not any(is_show({"what": w}) for w in ("Showcase", "Art show opening", "Craft show", "Trade show")),
       "a kind that only says show is one; an art, craft or trade show, on all day, is not")
    quote = "Christmas Concert on December 7 at 1:30pm 7:00pm."
    afternoon = {"event": "p1", "title": "Afternoon show", "day": "2026-12-07", "start": "1:30 PM", "end": "",
                 "page": post["url"], "quote": quote}
    evening = dict(afternoon, title="Evening show", start="7 PM")
    first = {"event": "p1", "when": "2026-12-07", "start": "1:30 PM", "page": post["url"], "quote": quote}
    answer = lambda *xs: "".join(json.dumps(x) + "\n" for x in xs)
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=on_day))
        out = io.StringIO()
        with redirect_stdout(out):
            got = prepare(folder / "parts", r.db, date(2026, 12, 7), site.get, posts=fake_posts, shows=True)
        batch = [json.loads(l) for l in (folder / "parts" / "batch.txt").read_text().splitlines()]
        prep_line = batch[0]
        ok(asked_posts == [["c1"]] and [b["title"] for b in batch] == [prep["title"]] and prep_line["from"] == "2026-12-07T00:00:00"
           and prep_line["listed"] == "2026-12-07 7 PM" and any("event_date=lte.2026-12-08" in c[1] for c in r.db.calls)
           and any(p["url"] == post["url"] and "1:30pm 7:00pm" in p["text"] for p in prep_line["pages"]),
           f"the noon check reads the shows of today and tomorrow only, with their hosts' newest posts; a show's day "
           f"counts from its start: {asked_posts} {batch}")
        ok("1 shows today or tomorrow, their hosts' newest posts: 1 (3 pages from the social watch's reads, 1 read for "
           "$0.004)" in out.getvalue(), f"its line says what the posts cost: {out.getvalue()}")
        (folder / "parts.jsonl").write_text(answer(afternoon, evening, first))
        (folder / "parts-2.jsonl").write_text(answer(dict(afternoon, title="Matinee"), evening, first))
        r.db.calls.clear()
        dry = keep(r, dry_run=True)
        ok(not r.db.writes() and any(l.startswith("- Time fixed: Upper School Christmas Concert (Event c1): 2026-12-07 7 PM "
                                                  "to 2026-12-07 1:30 PM") and "dry run" in l for l in dry),
           f"a dry run says the card's new start and writes nothing: {dry}")
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=on_day))
        lines = keep(r)
        w = r.db.writes()
        ok([(m, p.split("?")[0]) for m, p, _ in w[:4]] == [("POST", "event_parts"), ("POST", "event_mentions"),
                                                           ("DELETE", "event_parts"), ("POST", "rpc/feed_judge")]
           and [p["starts_at"] for p in w[0][2]] == ["2026-12-07T13:30:00-06:00", "2026-12-07T19:00:00-06:00"]
           and w[1][2] == [{"event_id": "c1", "source_name": "St. John's Prep", "source_url": post["url"], "trust": "official",
                            "sure": True, "host_words": post["words"]}]
           and w[3][2]["p_row"]["event_id"] == "c1" and w[3][2]["p_row"]["read_as"] == "host post"
           and w[3][2]["p_row"]["fix"] == {"event_date": "2026-12-07", "start_time": "1:30 PM", "moved_at": None},
           f"the Prep's day-of post makes two parts, its words kept on a mention, and a 1:30 PM card start that is no "
           f"move (7 PM still plays): {w}")
        ok(lines[1] == "- Parts of Events: 2" and not any("Times disagree" in l for l in lines), f"the report: {lines}")
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=dict(on_day, morning_reports=[{"report": "Morning watch\n- Parts: 9"}])))
        said = noon_report(r, lines)
        ok(r.db.writes() == [("PATCH", "morning_reports?day=eq.2026-12-07",
                              {"report": "Morning watch\n- Parts: 9\n\nNoon show check\n" + "\n".join(lines)})]
           and said == ["[parts] the noon show check's lines added to today's morning report"] and noon_report(r, lines) == []
           and TIME_FIXED.match(next(l for l in lines if l.startswith("- Time fixed")).replace("(Event c1)", f"(Event {'0' * 36})")),
           f"the noon lines go once into today's morning report, where Sunday's follow-up reads its fix: {r.db.writes()} {said}")
        ok(noon_report(Run(Path(tmp) / "other", date(2026, 12, 7), FakeDb()), lines)
           == ["[parts] no morning report today to add the noon show check's lines to"], "no morning report: a line, no write")

        (folder / "parts-2.jsonl").write_text(answer(evening))
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=on_day))
        r.part("parts/kept.json").path.unlink()
        lines = keep(r)
        ok(not r.db.writes("club_events") and any(l.startswith("- Times disagree: Upper School Christmas Concert (Event c1): "
                                                              "the card says 2026-12-07 7 PM; the host's words say 2026-12-07 "
                                                              "1:30 PM, one helper only") for l in lines),
           f"a time one helper alone found: a Times disagree line, the card stays: {lines}")

    # At creation: an Event saved this morning goes to the helpers with its host's pages and newest posts, whatever its
    # pages say; where the helpers' times differ it has the line (it is live either way); where they agree, the fix.
    lighting = {"id": "n1", "created_at": "2026-12-09T12:10:00+00:00", "title": "Tree Lighting", "what": "Tree lighting",
                "event_date": "2026-12-11", "start_time": "6 PM", "end_at": "2026-12-12T02:00:00+00:00", "all_day": False,
                "location": "City Hall", "place_entry_id": "city", "source_url": "https://wjon.example/lighting"}
    made = {"event_parts": [], "club_events?select=id,title": [bingo], "club_events?select=id,created_at": [lighting],
            "event_mentions": [], "sources": [{"entry_id": "city", "url": "https://city.example/calendar"}],
            "club_events?select=id,event_date": [], "rpc/feed_judge": "fixed"}
    pages_ = {"https://wjon.example/lighting": "Tree Lighting at City Hall, Friday Dec. 11, 6 PM",
              "https://city.example/calendar": "Tree Lighting Dec. 11 at 6:30 PM", "https://legion.example/": "Bingo"}
    asked_posts.clear()
    later = {"event": "p1", "when": "2026-12-11", "start": "6:30 PM", "page": "https://city.example/calendar",
             "quote": "Tree Lighting Dec. 11 at 6:30 PM"}
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 9), FakeDb(answers=made))
        with redirect_stdout(io.StringIO()):
            got = prepare(folder / "parts", r.db, date(2026, 12, 9), pages_.get, posts=fake_posts)
        ok([e["id"] for e in got] == ["n1"] and asked_posts == [["n1"]]
           and "created_at=gte.2026-12-09T00%3A00%3A00-06%3A00" in next(c[1] for c in r.db.calls if "created_at" in c[1]),
           f"a weekday reads only this morning's new Events' hosts' posts, and sends the new Event: {got} {asked_posts}")
        (folder / "parts.jsonl").write_text(answer(later))
        (folder / "parts-2.jsonl").write_text(answer({"event": "p1", "title": "x", "day": "2026-12-20", "start": "1 PM",
                                                      "quote": "nothing"}))
        r.db.calls.clear()
        lines = keep(r)
        ok(not r.db.writes("club_events") and "- Times disagree: Tree Lighting (Event n1): the card says 2026-12-11 6 PM; the "
           "host's words say 2026-12-11 6:30 PM, one helper only; the card stays until both helpers agree" in lines,
           f"a new Event whose sources disagree gets the line and stays as saved: {lines}")
        (folder / "parts-2.jsonl").write_text(answer(dict(later, quote="City calendar: Tree Lighting Dec. 11 at 6:30 PM")))
        r = Run(folder, date(2026, 12, 9), FakeDb(answers=made))
        r.part("parts/kept.json").path.unlink()
        lines = keep(r)
        ok([w[2]["p_row"]["fix"] for w in r.db.writes("rpc/feed_judge")] == [{"event_date": "2026-12-11", "start_time": "6:30 PM",
                                                                               "end_at": "2026-12-12T02:00:00+00:00"}]
           and not r.db.writes("club_events")
           and any(l.startswith("- Time fixed: Tree Lighting (Event n1): 2026-12-11 6 PM to 2026-12-11 6:30 PM") for l in lines),
           f"both helpers giving the host's 6:30 PM: the card moves there: {r.db.writes()} {lines}")

    # The 2026-12-07 dry run: a calendar's bare date and time, or a club's "2nd and 4th Thursday at 6pm", is no proof
    # of this Event's time; and older words never take away a show the Event already has (the Prep's card at 1:30 PM,
    # its 1:30 show saved, would have gone back to 7 PM from the day before's post).
    meeting = {"id": "g1", "title": "Monthly Meeting", "listed": datetime(2026, 12, 21, 19), "starts": datetime(2026, 12, 21, 19),
               "ends": datetime(2026, 12, 22)}
    bare = {"event": "p1", "when": "2026-12-22", "start": "7 PM", "page": "https://legion.example/calendar",
            "quote": "Tuesday, December 22, 2026 Time: 7:00 PM"}
    fix, line = new_time(meeting, [bare], [bare])
    ok(fix is None and "its quote not naming this Event's day, time and title" in line,
       f"a quote that doesn't name the Event moves nothing; it is a Times disagree line: {line}")
    saved_show = dict(on_day, event_parts=[{"starts_at": "2026-12-07T19:30:00+00:00"}],
                      **{"club_events?select=id,title": [dict(prep, start_time="1:30 PM")]})
    older = {"event": "p1", "when": "2026-12-07", "start": "7 PM", "page": "https://www.instagram.com/p/old/",
             "quote": "Christmas Concert on December 7 at 7:00pm"}
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 6), FakeDb(answers=saved_show))
        with redirect_stdout(io.StringIO()):
            prepare(folder / "parts", r.db, date(2026, 12, 6), site.get, posts=fake_posts, sunday=True)
        (folder / "parts.jsonl").write_text(answer(older))
        (folder / "parts-2.jsonl").write_text(answer(older))
        r.db.calls.clear()
        lines = keep(r, dry_run=True)
        ok(not any(l.startswith("- Time fixed") for l in lines)
           and any(l.startswith("- Times disagree: Upper School Christmas Concert (Event c1): the card says 2026-12-07 1:30 PM; "
                                "the host's words say 2026-12-07 7 PM") and "1:30 PM is one of its saved shows" in l for l in lines),
           f"older words never take away a saved show: a Times disagree line, the card stays: {lines}")

    # The Prep (research 15; agent-architecture 20: no check drops a show another check saved). The noon check saved the
    # 1:30 PM and 7 PM shows from the day-of post; the next morning's re-read of the school's page finds only 7 PM. The
    # 1:30 PM show stays: only the page or post a part came from, read again and no longer giving it, takes it away.
    def parts_table(saved):
        rows = [dict(x) for x in saved]

        def answer(method, path, body):
            if method == "POST":
                for x in body:
                    rows[:] = [y for y in rows if (y["starts_at"], y["title"]) != (x["starts_at"], x["title"])] + [dict(x)]
            elif method == "DELETE":
                where = [kv.split("=", 1) for kv in path.split("?", 1)[1].split("&")]
                hit = lambda y: all(urllib.parse.unquote(v)[3:] == str(y.get(k)) if v.startswith("eq.") else
                                    datetime.fromisoformat(str(y[k])) < datetime.fromisoformat(urllib.parse.unquote(v)[3:])
                                    for k, v in where)
                rows[:] = [y for y in rows if not hit(y)]
            return [] if method != "GET" else rows
        return rows, answer
    page = "https://sjprep.net/concert"
    noon = [{"event_id": "c1", "title": t, "starts_at": at_, "source_url": post["url"], "found_at": "2026-12-07T18:00:00+00:00"}
            for t, at_ in (("Afternoon show", "2026-12-07T13:30:00-06:00"), ("Evening show", "2026-12-07T19:00:00-06:00"))]
    seven = {"event": "p1", "title": "Evening show", "day": "2026-12-07", "start": "7 PM", "end": "", "page": page,
             "quote": "Christmas Concert, December 7 at 7:00pm"}
    concert = {"id": "c1", "title": prep["title"], "source_name": "St. John's Prep", "starts": "2026-12-07T19:00:00",
               "ends": "2026-12-07T21:00:00", "location": "Chapel", "place_entry_id": "st-johns-prep", "show": True,
               "source_url": page, "source_uid": None, "elsewhere": [], "all_day": False, "end_at": None, "posts": {}}
    for saved, want, why in ((noon, ["1:30 PM", "7 PM"], "a re-read that lacks the noon check's 1:30 PM show keeps it"),
                             ([dict(x, source_url=page) for x in noon], ["7 PM"],
                              "the host's own page, read again and no longer giving a part, takes it away")):
        rows, table = parts_table(saved)
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "morning"
            (folder / "parts").mkdir(parents=True)
            (folder / "parts" / "found.json").write_text(json.dumps({"today": "2026-12-08", "events": {"p1": concert}}))
            for n in READINGS:
                (folder / n).write_text(answer(seven, DONE))
            keep(Run(folder, date(2026, 12, 8), FakeDb(answers={"event_parts": table, "rpc/feed_judge": "fixed"})))
        left = sorted(clock(datetime.fromisoformat(x["starts_at"]).astimezone(LOCAL).time()) for x in rows)
        ok(left == want, f"{why}: {left}")

    # Magic the Gathering (2026-12-08, research 15): the host's Instagram post moved it from the campus calendar's 6 PM
    # to 6:30 PM; the next morning's re-read of the calendar put 6 PM back, for the fix left no stamp. Now the fix goes
    # through the time rule (main_source.time_rule) and public.feed_judge, which keeps what it replaced.
    import writer_wins as ww
    ig = "https://www.instagram.com/p/magic/"
    magic = {"id": "mg", "title": "Magic the Gathering", "source_name": "CSB/SJU", "starts": "2026-12-11T18:00:00",
             "ends": "2026-12-11T21:00:00", "location": "Clemens Library", "place_entry_id": "clemens", "show": False,
             "source_url": "https://my.csbsju.edu/public/events/4534140", "source_uid": None, "elsewhere": [],
             "all_day": False, "end_at": "2026-12-11T21:00:00-06:00", "posts": {}}
    said = {"event": "p1", "when": "2026-12-11", "start": "6:30 PM", "page": ig,
            "quote": "Magic the Gathering is back Thursday Dec. 11, 6:30 PM in Clemens"}
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        (folder / "parts").mkdir(parents=True)
        (folder / "parts" / "found.json").write_text(json.dumps({"today": "2026-12-08", "events": {"p1": magic}}))
        for n in READINGS:
            (folder / n).write_text(answer(said, DONE))
        r = Run(folder, date(2026, 12, 8), FakeDb(answers={"rpc/feed_judge": "fixed"}))
        lines = keep(r)
    row = r.db.writes("rpc/feed_judge")[0][2]["p_row"] if r.db.writes("rpc/feed_judge") else {}
    ok(row.get("read_as") == "host post" and row.get("fix") == {"event_date": "2026-12-11", "start_time": "6:30 PM",
                                                                "end_at": "2026-12-11T21:00:00-06:00"}
       and any(l.startswith("- Time fixed: Magic the Gathering (Event mg): 2026-12-11 6 PM to 2026-12-11 6:30 PM") for l in lines),
       f"Magic: the post's 6:30 PM goes live through public.feed_judge, stamped: {r.db.writes()} {lines}")
    was = {"event_date": "2026-12-11", "start_time": "6 PM", "end_at": "2026-12-11T21:00:00-06:00"}  # what feed_judge keeps
    card = ww._listed(title="Magic the Gathering", event_date="2026-12-11", start_time="6:30 PM", shows_from="2026-11-27",
                      end_at="2026-12-11T21:00:00-06:00", judge_was=was)
    reread = ww._read(title="Magic the Gathering", start="2026-12-11T18:00:00-06:00", end="2026-12-11T21:00:00-06:00")
    sent = ww._sent([reread], [card]) or {}
    unstamped = ww._sent([reread], [dict(card, judge_was={})]) or {}
    ok("start_time" not in sent and unstamped.get("start_time") == "6 PM",
       f"the next re-read of the calendar's 6 PM keeps the stamped 6:30 PM (without the stamp it put 6 PM back): {sent} {unstamped}")

    # Sunday sweep: every Event in the next 14 days against its host's newest posts; a missing show becomes a part.
    musical = {"id": "m1", "title": "Holiday Musical", "what": "Musical", "event_date": "2026-12-22", "start_time": "7 PM",
               "end_at": None, "all_day": False, "location": "Auditorium", "place_entry_id": "school",
               "source_url": "https://school.example/musical"}
    matinee_post = {"url": "https://www.instagram.com/p/m/", "entry_id": "school", "name": "School",
                    "words": "Holiday Musical Dec 22 at 2 PM and 7 PM", "text": "Holiday Musical Dec 22 at 2 PM and 7 PM"}
    sweep = {"event_parts": [], "club_events?select=id,title": [musical], "event_mentions": [], "sources": [],
             "club_events?select=id,event_date": [], "rpc/feed_judge": "fixed"}
    two, seven = ({"event": "p1", "title": t, "day": "2026-12-22", "start": h, "end": "", "page": matinee_post["url"],
                   "quote": "Holiday Musical Dec 22 at 2 PM and 7 PM"} for t, h in (("Matinee", "2 PM"), ("Evening", "7 PM")))
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 13), FakeDb(answers=sweep))
        with redirect_stdout(io.StringIO()):
            got = prepare(folder / "parts", r.db, date(2026, 12, 13), {"https://school.example/musical": "Holiday Musical, Dec 22, 7 PM"}.get,
                          posts=lambda evs: ([matinee_post], 0.0, 1, 0))
        ok([e["id"] for e in got] == ["m1"] and any("event_date=lte.2026-12-27" in c[1] for c in r.db.calls),
           f"on a Sunday the next 14 days are read, and a show with a time in its host's post goes: {got}")
        (folder / "parts.jsonl").write_text(answer(two, seven, dict(two, when="2026-12-22")))
        (folder / "parts-2.jsonl").write_text(answer(two, seven, dict(two, when="2026-12-22")))
        r.db.calls.clear()
        lines = keep(r)
        w = [c for c in r.db.writes() if c[1] != "rpc/record_two_check_splits"]  # the splits kept: Two-checks' own
        ok([p["title"] for p in w[0][2]] == ["Matinee", "Evening"] and w[-1][2]["p_row"]["fix"]["start_time"] == "2 PM"
           and any(l.startswith("- Time fixed: Holiday Musical (Event m1): 2026-12-22 7 PM to 2026-12-22 2 PM") for l in lines),
           f"the Sunday sweep adds the missing 2 PM show as a part and the card starts at it: {w} {lines}")

    # Follow-up (Sunday): last week's lines, read back from the morning reports.
    a1, a2, a3 = (f"00000000-0000-0000-0000-0000000000a{i}" for i in (1, 2, 3))
    reports = [{"day": "2026-12-08", "report": f"Morning watch\n- Time fixed: Concert (Event {a1}): 2026-12-14 7 PM to "
                                               f"2026-12-14 1:30 PM, from https://x: \"q\"\n- Time fixed: Bingo (Event {a2}): "
                                               f"2026-12-15 6 PM to 2026-12-15 7 PM, from https://y: \"q\""},
               {"day": "2026-12-09", "report": f"- Times disagree: Craft Fair (Event {a3}): the card says 2026-12-16 9 AM; "
                                               f"the host's words say 2026-12-16 10 AM, one helper only; the card stays"}]
    fair = dict(fair, id=a3, event_date="2026-12-16", start_time="9 AM", end_at=None)
    rows_now = [{"id": a1, "status": "approved", "title": "Concert", "event_date": "2026-12-14", "start_time": "1:30 PM"},
                {"id": a2, "status": "approved", "title": "Bingo", "event_date": "2026-12-15", "start_time": "6 PM"},
                {"id": a3, "status": "approved", "title": "Craft Fair", "event_date": "2026-12-16", "start_time": "9 AM"}]
    follow = {"event_parts": [], "club_events?select=id,title": [fair], "event_mentions": [], "sources": [],
              "club_events?select=id,event_date": [], "morning_reports": reports, "club_events?select=id,status": rows_now,
              "rpc/feed_judge": "fixed"}
    doors = {"event": "p1", "title": "Doors", "day": "2026-12-16", "start": "9 AM", "end": "", "page": "https://hall.example/fair",
             "quote": "Craft Fair Dec. 16, doors 9 AM"}
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 13), FakeDb(answers=follow))
        with redirect_stdout(io.StringIO()):
            got = prepare(folder / "parts", r.db, date(2026, 12, 13), lambda url: "", posts=lambda evs: ([], 0.0, 0, 0))
        ok([e["id"] for e in got] == [a3] and any(c[1].startswith("morning_reports?select=day,report&day=gte.2026-12-06&day=lt.2026-12-13")
                                                 for c in r.db.calls),
           f"last week's lines are read back and their Events go to the helpers first: {got}")
        (folder / "parts.jsonl").write_text(answer(doors))
        (folder / "parts-2.jsonl").write_text(answer(doors))
        r.db.calls.clear()
        lines = keep(r)
        ok([(w[2]["p_row"]["event_id"], w[2]["p_row"]["fix"]) for w in r.db.writes("rpc/feed_judge")]
           == [(a2, {"event_date": "2026-12-15", "start_time": "7 PM"})] and not r.db.writes("club_events")
           and "- Follow-up: Concert: last week's time fix held (2026-12-14 1:30 PM); closed" in lines
           and f"- Time fixed again: Bingo (Event {a2}): 2026-12-15 6 PM to 2026-12-15 7 PM, last week's fix came undone" in lines
           and "- Follow-up: Craft Fair: both helpers agree with the card now (2026-12-16 9 AM); closed" in lines,
           f"the follow-up closes a fix that held, makes again one that came undone, and closes a settled line: {lines}")
        ok(TIME_FIXED.match(f"- Time fixed again: Bingo (Event {a2}): 2026-12-15 6 PM to 2026-12-15 7 PM, last week's fix "
                            f"came undone").groups()[2:] == ("2026-12-15", "7 PM"), "a fix made again is followed up next Sunday too")

    # The hosts' newest posts: a page the social watch read in the last 2 days comes from its run, free; only the rest
    # is read for pay.
    import social
    was = {k: getattr(social, k) for k in ("all_pages", "by_name", "api", "run_pages", "items")}
    asked = []

    def apify(method, path, body=None):
        asked.append((method, path, body))
        if path.startswith("/actor-tasks/tb/runs"):
            return {"data": {"items": [{"id": "r1", "status": "SUCCEEDED", "startedAt": "2026-12-13T01:00:00Z",
                                        "defaultDatasetId": "d1"}]}}
        if path == "/actor-tasks":
            return {"data": {"id": "tt"}}
        if "/runs?waitForFinish=0" in path:
            return {"data": {"id": "r2", "status": "READY"}}
        if path.startswith("/actor-runs/r2"):
            return {"data": {"id": "r2", "status": "SUCCEEDED", "usageTotalUsd": 0.002, "defaultDatasetId": "d2"}}
        raise AssertionError(path)
    try:
        social.all_pages = lambda root: [
            {"entry_id": "prep", "name": "Prep", "kind": "facebook", "url": "https://www.facebook.com/Prep", "busy": True},
            {"entry_id": "prep", "name": "Prep", "kind": "instagram", "url": "https://www.instagram.com/prep", "busy": False},
            {"entry_id": "else", "name": "Else", "kind": "facebook", "url": "https://www.facebook.com/else", "busy": True}]
        social.by_name = lambda path: {
            "bp-busy-facebook": {"id": "tb", "stats": {"lastRunStartedAt": "2026-12-13T01:00:00Z"}},
            "bp-weekly-mon-instagram": {"id": "tw", "stats": {"lastRunStartedAt": "2026-12-07T21:00:00Z"}}}
        social.api = apify
        social.run_pages = lambda rid: ["https://www.facebook.com/prep", "https://www.facebook.com/else"] if rid == "r1" else []
        social.items = lambda ds: {
            "d1": [{"facebookUrl": "https://www.facebook.com/Prep", "postId": "1", "url": "https://www.facebook.com/Prep/posts/1",
                    "text": "Christmas Concert today at 1:30pm and 7:00pm in the Great Hall, all welcome", "time": "2026-12-13T16:00:00Z"},
                   {"facebookUrl": "https://www.facebook.com/else", "postId": "9", "url": "https://www.facebook.com/else/posts/9",
                    "text": "Another place's post at 5 PM with enough words to need no pictures read", "time": "2026-12-13T16:00:00Z"}],
            "d2": [{"ownerUsername": "prep", "id": "2", "url": "https://www.instagram.com/p/2/",
                    "caption": "Christmas Concert today at 1:30pm and 7:00pm in the Great Hall, all welcome",
                    "timestamp": "2026-12-13T16:00:00Z"}]}[ds]
        got, cost, saved, paid = host_posts([{"place_entry_id": "prep"}], datetime(2026, 12, 13, 18, tzinfo=timezone.utc))
        started = [(p, b) for m, p, b in asked if "/runs?waitForFinish=0" in p]
        asked.clear()
        noon = host_posts([{"place_entry_id": "prep"}], datetime(2026, 12, 13, 18, tzinfo=timezone.utc), fresh=True)
        noon_started = [b for m, p, b in asked if "/runs?waitForFinish=0" in p]
        noon_saved = [p for m, p, b in asked if p.startswith("/actor-tasks/tb/")]
    finally:
        for k, v in was.items():
            setattr(social, k, v)
    ok(sorted(p["url"] for p in got) == ["https://www.facebook.com/Prep/posts/1", "https://www.instagram.com/p/2/"]
       and (cost, saved, paid) == (0.002, 1, 1) and len(started) == 1
       and started[0][1]["usernames"] == ["https://www.instagram.com/prep"] and started[0][1]["onlyPostsNewerThan"] == "2026-12-05T18:00:00"
       and not any(p.startswith("/actor-tasks/tw/") for m, p, b in asked),
       f"the busy read's Facebook post is reused free; only the Instagram page no read reached in 2 days is paid for, back "
       f"8 days; another host's post is not taken: {got} {started} {asked}")
    ok(noon[2:] == (0, 2) and not noon_saved and len(noon_started) == 2
       and {b.get("onlyPostsNewerThan") for b in noon_started} == {"2026-12-11T18:00:00"},
       f"the noon check reads every host page fresh for pay, back 2 days, and no saved read: {noon} {noon_started}")

    # A Times disagree goes to the host's own listing first (watch-every-place 65): the Vigil of 2026-12-09.
    vigil = {"id": "v1", "title": "Vigil for Sister Bernard Heit", "listed": datetime(2026, 12, 10, 19, 30),
             "source_url": "https://my.csbsju.edu/public/events/5007440"}
    same = by_listing(None, vigil, settle=lambda row, ask, feeds: ({}, "https://campus/5007440/"))
    ok(same == (None, "- Times settled: Vigil for Sister Bernard Heit (Event v1): the card's 2026-12-10 7:30 PM is its host's "
                      "own listing's (https://campus/5007440/); no question"), f"the listing says the card's time: settled {same}")
    moved = by_listing(None, vigil, settle=lambda row, ask, feeds: ({"start_time": "7 PM"}, "https://campus/5007440/"))
    ok(moved[0] == {"day": date(2026, 12, 10), "start": time(19), "page": "https://campus/5007440/",
                    "quote": "its host's own listing"} and moved[1] is None, f"the listing's other time: a fix {moved}")
    ok(by_listing(None, vigil, settle=lambda row, ask, feeds: None) is None, "no listing answers: the line stays")

    # Backlog 69: the Rod and Gun Club meets at the Legion, and the Legion's home page gives its own membership meeting
    # the next day. The Legion's pages are another host's, so a quote there must name the club.
    from morning_run import FakeDb as Fake
    legion, club = "https://johnkuebelbeckpost328.org/", "https://stjoerodandgunclub.org/event/june-monthly-meeting/2026-12-21/"
    rod = {"id": "rg", "title": "Monthly Meeting", "listed": datetime(2026, 12, 21, 19), "starts": datetime(2026, 12, 21, 19),
           "ends": datetime(2026, 12, 21, 21), "place_entry_id": "328-american-legion-post", "source_url": club,
           "source_name": "St Joe Rod and Gun Club"}
    hall = Fake(answers={"event_mentions": [], "sources": [{"entry_id": "328-american-legion-post", "url": legion}]})
    got, _ = pages_of(hall, [rod], read=lambda u: "Monthly Membership Meeting 12/22/26, 7:00PM")
    ok({p["url"]: p["elsewhere"] for p in got["rg"]} == {club: False, legion: True},
       f"the Event's own page is the club's, the Legion's page is another host's: {got}")
    home = Fake(answers={"event_mentions": [], "sources": [{"entry_id": "saint-johns-prep", "url": "https://sjprep.net/calendar"}]})
    got, _ = pages_of(home, [dict(rod, place_entry_id="saint-johns-prep", source_url="https://sjprep.net/events/1")],
                      read=lambda u: "Monthly Meeting 12/22/26, 7:00PM")
    ok(not any(p["elsewhere"] for p in got["rg"]), f"a place that is the Event's own host: its pages count: {got}")
    said = {"event": "p1", "when": "2026-12-22", "start": "7 PM", "page": legion,
            "quote": "Monthly Membership Meeting 12/22/26, 7:00PM"}
    fix, line = new_time(dict(rod, elsewhere=[legion]), [said], [said])
    ok(fix is None and line.startswith("- Times disagree: Monthly Meeting (Event rg)"),
       f"another host's meeting on the hall's page moves nothing: {fix} {line}")
    named = dict(said, quote="Rod and Gun Club Monthly Meeting 12/22/26, 7:00PM")
    fix, line = new_time(dict(rod, elsewhere=[legion]), [named], [named])
    ok(fix and fix["day"] == date(2026, 12, 22) and line is None, f"the hall's page naming the club still fixes it: {fix} {line}")
    ok(new_time(rod, [said], [said])[0], "without the mark the same quote was a fix (the Miss of 2026-12-16)")

    # Sunday's follow-up: last week's fix came undone because the club's own listing put the card back. Its listing
    # gives the card's time, so the fix is closed, not made again.
    undone = Fake(answers={"club_events?select=id,status": [{"id": "rg", "status": "approved", "title": "Monthly Meeting",
                                                              "event_date": "2026-12-21", "start_time": "7 PM", "source_url": club}],
                           "rpc/feed_judge": "fixed"})
    again = {"fixed": {"rg": {"title": "Monthly Meeting", "day": "2026-12-22", "start": "7 PM"}}, "disagree": {}}
    none = {"fixed": set(), "disagree": set(), "read": set()}
    lines = follow_up(undone, again, none, date(2026, 12, 20), False, settle=lambda row, ask, feeds: ({}, club))
    ok(not undone.writes() and lines == [f"- Follow-up: Monthly Meeting: last week's time fix came undone, and its host's own "
                                         f"listing gives the card's 2026-12-21 7 PM ({club}); closed"],
       f"the host's own listing gives the card's time: closed, nothing written: {lines} {undone.writes()}")
    lines = follow_up(undone, again, none, date(2026, 12, 20), False, settle=lambda row, ask, feeds: None)
    ok([(m, p, b["p_row"]["fix"]) for m, p, b in undone.writes()] == [("POST", "rpc/feed_judge", {"event_date": "2026-12-22", "start_time": "7 PM"})],
       f"no listing answers: made again, as before: {lines}")
    # A follow-up is not a new post (agent-architecture 20): last week's fix is made again only while no newer post of
    # its host has moved the card since. Here a post on Dec 17 moved it to 8 PM; last week's 7 PM (Dec 14) stays undone.
    stamps = [{"judged_at": "2026-12-14T11:20:00+00:00"}, {"judged_at": "2026-12-17T12:05:00+00:00"}]
    since = lambda m, p, b: [x for x in stamps if "judged_at=gte." not in p or x["judged_at"] >= urllib.parse.unquote(
        p.split("judged_at=gte.")[1].split("&")[0])]
    moved = Fake(answers={"club_events?select=id,status": [{"id": "rg", "status": "approved", "title": "Monthly Meeting",
                                                             "event_date": "2026-12-22", "start_time": "8 PM", "source_url": club}],
                          "feed_judgments": since, "rpc/feed_judge": "fixed"})
    week = {"fixed": {"rg": {"title": "Monthly Meeting", "day": "2026-12-22", "start": "7 PM", "on": "2026-12-14"}}, "disagree": {}}
    lines = follow_up(moved, week, none, date(2026, 12, 20), False, settle=lambda row, ask, feeds: None)
    ok(not moved.writes() and lines == ["- Follow-up: Monthly Meeting: last week's time fix came undone; not made again: "
                                        "its host's newer post moved it since 2026-12-14"],
       f"a newer post of its host's wins over last week's fix made again: {lines} {moved.writes()}")
    stamps.pop()
    lines = follow_up(moved, week, none, date(2026, 12, 20), False, settle=lambda row, ask, feeds: None)
    ok([b["p_row"]["fix"] for m, p, b in moved.writes()] == [{"event_date": "2026-12-22", "start_time": "7 PM"}],
       f"only last week's own stamp: made again: {lines} {moved.writes()}")
    ok(last_week(Fake(answers={"morning_reports": [{"day": "2026-12-14", "report": f"- Time fixed: Bingo (Event {'0' * 36}): "
                                                   f"2026-12-15 6 PM to 2026-12-15 7 PM, from https://y: \"q\""}]}),
                 date(2026, 12, 20))["fixed"]["0" * 36]["on"] == "2026-12-14", "last week's fix keeps the day it was made")
    undone.calls.clear()
    lines = follow_up(undone, again, dict(none, read={"rg"}), date(2026, 12, 20), False, settle=lambda row, ask, feeds: None)
    ok(not undone.writes() and "this week's read finds no other time than the card's 2026-12-21 7 PM; closed" in lines[0],
       f"read this week, no other time found: closed, nothing written: {lines} {undone.writes()}")
    joe = dict(said, quote="St. Joe Legion Club Monthly Meeting 12/22/26, 7:00PM", page=legion.rstrip("/"))
    ok(new_time(dict(rod, elsewhere=[legion]), [joe], [joe])[0] is None,
       "'St. Joe' and 'Club' are no proof of the Rod and Gun Club, and the page is matched by its site")
    bare = Fake(answers={"event_mentions": [], "sources": []})
    got, _ = pages_of(bare, [dict(rod, place_entry_id="saint-johns-prep", source_url="https://sjprep.net/events/1")],
                      read=lambda u: "Monthly Meeting 12/22/26, 7:00PM",
                      posts=[{"entry_id": "saint-johns-prep", "url": "https://www.facebook.com/Prep/posts/9", "text": "x"}])
    ok(not any(p["elsewhere"] for p in got["rg"]), f"a place with no fetched pages: its own posts still count: {got}")

    # event-schedule 04 (parts from detail pages): SJCS Christmas Program's link was its school's calendar, a list page
    # whose row gives its start and end only; "Two Programs: 1:00 PM and 6:00 PM" is on the Event's own page, the row's
    # link. The step follows that link, and the helpers get the page.
    listing = "https://ccsprek12.org/events"
    row = lambda slug, title, at: (f'<article><h1 class="eventlist-title"><a href="/events/{slug}" class="eventlist-title-link">'
                                   f'{title}</a></h1>\n<li>Wednesday, December 16, 2026</li>\n<li>{at}</li>\n<li>8:00 PM</li>\n'
                                   f'<li>Google Calendar</li>\n<li>ICS</li>\n<a href="/events/{slug}">View Event &rarr;</a></article>\n')
    calendar = ('<html><body><a href="/events">Events</a>\n' + "<p>Faculty &amp; Staff</p>\n" * 400  # long, as the real one
                + row("sjcs-christmas-program", "SJCS Christmas Program", "1:00 PM")
                + row("seas-christmas-concert", "SEAS Christmas Concert", "12:15 PM")
                + row("open-house-week", "Open House Week", "8:30 AM") + row("open-house-week-2", "Open House Week", "8:30 AM")
                + '<a href="https://tickets.example/gala">Cathedral Winter Gala</a></body></html>')
    ok(own_page(calendar, listing, "SJCS Christmas Program") == listing + "/sjcs-christmas-program"
       and own_page(calendar, listing, "Open House Week") is None and own_page(calendar, listing, "Cathedral Winter Gala") is None
       and own_page(calendar, listing, "Events") is None and own_page(calendar, listing, "Spring Play") is None,
       "a list page's row gives the Event's own page: the one link of its title on that site; two rows of one title, a "
       "link to another site, the page itself or no row give none")
    sjcs = {"id": "s1", "title": "SJCS Christmas Program", "what": "Program", "event_date": "2026-12-16", "start_time": "1 PM",
            "end_at": "2026-12-17 02:00:00+00", "all_day": False, "location": "St. Joseph Catholic School",
            "place_entry_id": "st-joseph-catholic-school", "source_url": listing}
    seas = dict(sjcs, id="s2", title="SEAS Christmas Concert", start_time="12:15 PM", place_entry_id="seas")
    choir = dict(sjcs, id="s3", title="Choir Concert", start_time="7 PM", end_at=None, place_entry_id="church",
                 source_url="https://church.example/concert")
    texts = {listing: run.to_text(calendar),
             listing + "/sjcs-christmas-program": "Back to All Events\nSJCS Christmas Program\nWednesday, December 16, 2026\n"
                                                  "1:00 PM\n8:00 PM\nGoogle Calendar\nICS\nTwo Programs: 1:00 PM and 6:00 PM",
             listing + "/seas-christmas-concert": "SEAS Christmas Concert\nMonday, December 16, 2024\n12:15 PM\n8:00 PM\n"
                                                  "Two Concerts: 12:15 PM and 6:15 PM",
             "https://church.example/concert": "Choir Concert, Dec. 16 at 7 PM"}
    school = {"event_parts": [], "club_events?select=id,title": [sjcs, seas, choir], "club_events?select=id,event_date": [],
              "event_mentions": [], "sources": [{"entry_id": "st-joseph-catholic-school", "url": listing}]}
    read_, raws = [], []
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 14), FakeDb(answers=school))
        out = io.StringIO()
        with redirect_stdout(out):
            got = prepare(folder / "parts", r.db, date(2026, 12, 14), lambda u: read_.append(u) or texts[u],
                          raw=lambda u: raws.append(u) or calendar)
        batch = [json.loads(l) for l in (folder / "parts" / "batch.txt").read_text().splitlines()]
        ok([e["id"] for e in got] == ["s1"] and [p["url"] for p in batch[0]["pages"]] == [listing, listing + "/sjcs-christmas-program"]
           and "Two Programs: 1:00 PM and 6:00 PM" in batch[0]["pages"][1]["text"],
           f"an Event whose link is a list page goes to the helpers with its own page, the row's link: {got} {batch}")
        ok(raws == [listing] and len(read_) == len(set(read_)) == 4,
           f"the list page's links are read once for the Events that share it, each own page once, and a link that is no "
           f"list page is not read for its links: {raws} {read_}")
        ok("1 with a time besides" in out.getvalue(),
           f"a row's page for another year's Event of that title is left out, its times with it: {out.getvalue()}")
        day = dict(sjcs, starts=datetime(2026, 12, 16, 13), ends=datetime(2026, 12, 16, 20))
        ok(is_its_page("SJCS Christmas Program\nDecember 16\n1:00 PM and 6:00 PM\n© Copyright 2024\n320-258-2011", day)
           and not is_its_page("SJCS Christmas Program\nDecember 16, 2025\n1:00 PM\n© 2026", day),
           "the year is read where the page gives a date: a footer's year or a phone number is none")
        ok(own_page(calendar, "https://www.ccsprek12.org/events/", "SJCS Christmas Program")
           == "https://www.ccsprek12.org/events/sjcs-christmas-program" and plain("https://www.ccsprek12.org/events/") == plain(listing)
           and plain("https://x.gov/Calendar.aspx?EID=1") != plain("https://x.gov/Calendar.aspx?EID=2"),
           "a list page saved with www or a last / is the same page; two Events' pages that differ after ? are two")
        ok(is_its_page(texts[listing + "/sjcs-christmas-program"], day) and not is_its_page("Donate Now\nOffice Hours: 8am-4pm", day)
           and not is_its_page("SJCS Christmas Program\nThursday, December 17\n1:00 PM and 6:00 PM", day)
           and is_its_page("SJCS Christmas Program, Dec. 16: 1:00 PM and 6:00 PM", day),
           "a row's page is the Event's when it names the Event and its day; one that names neither, or another day, is not")
        show = lambda title, start: {"event": "p1", "title": title, "day": "2026-12-16", "start": start, "end": "",
                                     "page": listing + "/sjcs-christmas-program", "quote": "Two Programs: 1:00 PM and 6:00 PM"}
        for name in READINGS:
            (folder / name).write_text("\n".join(json.dumps(x) for x in (show("Afternoon program", "1 PM"),
                                                                         show("Evening program", "6 PM"), DONE)) + "\n")
        r.db.calls.clear()
        keep(r)
        w = r.db.writes("event_parts")
        ok(w and [(p["title"], p["starts_at"][11:16], p["source_url"]) for p in w[0][2]]
           == [("Afternoon program", "13:00", listing + "/sjcs-christmas-program"),
               ("Evening program", "18:00", listing + "/sjcs-christmas-program")],
           f"both shows on the Event's own page become its parts, the page their source: {w}")
    late = pages_of(FakeDb(answers=school), [dict(sjcs, starts=datetime(2026, 12, 16, 13), ends=datetime(2026, 12, 16, 20))],
                    read=lambda u: texts[u], minutes=0, raw=lambda u: calendar)
    ok(late == ({"s1": []}, 1), f"past its minutes the step follows no row's link either: {late}")

    failed = [why for good_, why in checks if not good_]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep"])
    ap.add_argument("--sunday", action="store_true", help="prepare the Sunday sweep and follow-up on any day")
    ap.add_argument("--shows", action="store_true", help="prepare the noon check of today's and tomorrow's shows")
    ap.add_argument("--noon", action="store_true", help="keep: add the lines to today's morning report")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from morning_run import Run
    r = Run(registry.find_root() / ".runs" / "morning", datetime.now(LOCAL).date(), run.Supabase())
    if a.step == "prepare":
        posts = (lambda evs: host_posts(evs, fresh=True)) if a.shows else host_posts
        prepare(r.folder / "parts", r.db, r.today, posts=posts, sunday=a.sunday or None, shows=a.shows)
    elif a.step == "keep":
        lines = keep(r, a.dry_run)
        print("\n".join(lines + (noon_report(r, lines, a.dry_run) if a.noon else [])))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
