#!/usr/bin/env python3
"""
event_parts.py: the parts of an Event at a time its host wrote: an artist talk, a reception, Santa's arrival (BP app
docs/plans/happening-now, ticket 03; event-schedule 01). Every Event, a festival evening as much as a week-long
exhibit, gets its pages read each morning; while a part is on, the app shows its Event as live (happening-now 04).

`prepare` takes every approved Event (games aside) still running or starting within LOOKAHEAD days and reads each one's
pages through the registry's polite fetch, each page once and never through Firecrawl (a paid read): its own page, the
pages that mentioned it, and its host's watched pages. A Facebook or Instagram page is never fetched (Apify is paid): in
its place come the host's own words the social read saved with its mention (event_mentions.host_words: a Facebook
event's About, a post's text). A long page keeps only the passages naming the Event. The free check: only an Event
whose passages state a clock time besides its own start and end goes on, at most MAX a morning, the soonest first, to
one batch for two helpers (sources/models/event-part.md), each on its own. One line says how many were candidates,
passed, were sent and were left by the cap; keep puts it in the morning report.

`keep`, a step of `morning.py finish`, writes a part only where both helpers found it on the same day at the same start,
each quoting the host's words with that time, inside the Event's days. Never a guess (Jesse, 2026-11-09: two separate
agent checks agreeing may write live). A part on the day, start and place of an Event already listed points at it
(`same_as`) rather than making a double (Jesse, 2026-11-05). The part's day must be the host's too: the quote names its
date, or a weekday the Event's days hold once, or the Event has one day only. Each Event read has its new parts
written, then its old ones taken away; one only a helper named parts for is left as it was. A part with no end runs 1
hour: get_event_parts applies it.

A show (a concert, play, musical, recital, tour or film showing: SHOW) has its times checked again at noon (event-schedule
04): `shows` reads the newest Facebook and Instagram posts of the hosts of every show today or tomorrow, so a show is
read the day before and on its day, through one small Apify task each kind (`bp-shows-<kind>`), and lays out the same
batch with those posts as its host's words. St. John's Prep's 1:30 PM Christmas concert was only in a Facebook post at
10 AM on its day (2026-12-07). Each performance of a show is a part, its listed start too; `keep` moves the card's start
to the first show both helpers found when they found the listed start as well, saves the post a kept part quotes as
the host's words on its mention (so the next morning reads it again in place of the post), and puts a show whose times
the helpers or its card disagree on on a "Times disagree" line. Nothing changes live but where both helpers agree.

  python3 sources/scripts/event_parts.py prepare
  python3 sources/scripts/event_parts.py shows
  python3 sources/scripts/event_parts.py keep --dry-run
  python3 sources/scripts/event_parts.py --selftest
"""

import argparse
import json
import re
import sys
import urllib.parse
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path
from time import monotonic

sys.path.insert(0, str(Path(__file__).resolve().parent))
import registry  # noqa: E402
import run  # noqa: E402
from batch import json_lines  # noqa: E402
from db import DbError  # noqa: E402
from read_events import CLOCK, LOCAL  # noqa: E402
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


def judge(event, a, b, existing=()):
    """(parts to write, report lines) for one Event from its two helpers' answers. A part is kept only where both
    helpers found it on the same day at the same start, each quoting the host's words with that time and that day. Its
    end when the other helper gave the same end at that start (a festival has several parts at 6 PM, each its own end)."""
    seen = {}
    for x in b:
        got = stated(x, event)
        if got:
            seen.setdefault(got[:2], set()).add(got[2])
    kept, left = [], []
    for x in a:
        got = stated(x, event)
        if not got:
            left.append(f"no stated time and day in {x.get('quote')!r}")
            continue
        if got[:2] not in seen:
            left.append(f"only one helper found {x.get('title')!r} on {got[0]} at {x.get('start')}")
            continue
        day, start, end = got
        starts = datetime.combine(day, start)
        if not event["starts"] <= starts < event["ends"]:
            left.append(f"{x.get('title')!r} on {day} at {x.get('start')} is outside the Event's days")
            continue
        kept.append({"event_id": event["id"], "title": str(x.get("title")).strip(),
                     "starts_at": starts.replace(tzinfo=LOCAL).isoformat(),
                     "ends_at": datetime.combine(day, end).replace(tzinfo=LOCAL).isoformat() if end and end in seen[got[:2]] else None,
                     "source_url": x.get("page") or "", "source_line": str(x.get("quote")).strip(),
                     "same_as": same_as(event, starts, existing, x.get("quote"))})
    return kept, left


# --- Which Events, and their pages ------------------------------------------------------------------------------

SHOW = re.compile(r"\b(concerts?|plays?|musicals?|recitals?|tours?|films?|movies?|showings?|theat(er|re)|ballet|opera)\b", re.I)
SHOW_DAYS = 1               # shows starting today or tomorrow: the noon read is each one's day before and its day
SHOW_POSTS = 5              # newest posts read a host page
SHOW_CAP = 0.50             # USD a run of each kind's task, the least Apify takes; alfalfa bills $0.0018 a Facebook post,
                            # topapi $0.0004 an Instagram one, nothing for a page with no new post: cents a day
LOOKAHEAD = 7               # days ahead an Event starting soon is read
MAX = 25                    # Events sent to the helpers a morning, the soonest first; the rest wait for tomorrow
PAGE_CHARS = 6000           # a page's words a helper gets
FETCH_MINUTES = 6           # the morning stops a command at 10: pages not fetched by then wait, the soonest Events' first
AROUND = 3                  # lines kept either side of one naming the Event, on a page longer than PAGE_CHARS
READINGS = ("parts.jsonl", "parts-2.jsonl")  # the two helpers' answers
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


def candidates(db, today):
    """Every approved Event running today or starting within LOOKAHEAD days, the soonest first. Games aside: two teams
    playing have no parts, and their schedule pages are all other games' times."""
    rows = db.rest("GET", "club_events?select=id,title,what,event_date,start_time,end_at,all_day,location,place_entry_id,source_url"
                          f"&status=eq.approved&cancelled_at=is.null&sport=is.null"
                          f"&or=(end_at.gte.{today},and(end_at.is.null,event_date.gte.{today}))"
                          f"&event_date=lte.{today + timedelta(LOOKAHEAD)}&order=event_date,id") or []
    out = [{**r, "starts": s, "ends": e} for r in rows for s, e in [span(r)] if e > datetime.combine(today, time(0))]
    return sorted(out, key=lambda e: e["starts"])


def more_times(event, pages):
    """The free check, no model and no paid read: whether the Event's passages state a clock time besides its own start
    and end. "4 – 8 PM" alone is the Event itself; "Santa arrives 4:30 PM" is a part to look for. Its own page (or the
    host's words saved for it) counts whole; another page only near a line naming the Event, so a shop's hours or the
    next Event on a host's calendar don't send it to the helpers (Jesse, 2026-11-15: 35 passes a morning became 21)."""
    said = set()
    for p in pages or []:
        said |= times_in(p["text"] if p.get("url") == event.get("source_url") else naming(p["text"], event["title"]))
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


def pages_of(db, events, read=polite, minutes=FETCH_MINUTES, posts=()):
    """(each Event's pages to read as [{url, text}], how many pages time left unfetched): its own, those that mentioned
    it, its host's watched ones. Each page is fetched once however many Events it serves, the soonest Events' first, for
    `minutes` at most; a Facebook or Instagram page never is, its saved words stand in. `posts`: the shows' hosts' newest
    posts (host_posts), each a page of its host's Events."""
    stop, late = monotonic() + minutes * 60, set()
    mentioned = mentions_of(db, [e["id"] for e in events])
    hosts = ",".join(sorted({e["place_entry_id"] for e in events if e.get("place_entry_id")})) or "none"
    hosted = db.rest("GET", f"sources?select=entry_id,url&entry_id=in.({hosts})&status=eq.active&method=eq.fetch") or []
    fetched, out = {}, {}
    for e in events:
        mine = [m for m in mentioned if m["event_id"] == e["id"]]
        urls = [e.get("source_url")] + [m["source_url"] for m in mine] \
            + [h["url"] for h in hosted if h["entry_id"] == e.get("place_entry_id")]
        got = [{"url": p["url"], "text": passages(p["text"], e["title"])} for p in posts
               if p.get("entry_id") == e.get("place_entry_id") and p["url"] not in urls]
        for u in dict.fromkeys(u for u in urls if u):
            if SOCIAL.search(u):
                text = next((m["host_words"] for m in mine if m["source_url"] == u and m.get("host_words")), "")
            else:
                if u not in fetched and monotonic() > stop:
                    late.add(u)
                elif u not in fetched:
                    try:
                        fetched[u] = read(u)
                    except Exception as ex:  # a page that can't be read is one line, the Event's others are still read
                        fetched[u] = ""
                        print(f"[parts] {u}: {' '.join(str(ex).split())[:120]}")
                text = fetched.get(u, "")
            text = passages(text, e["title"]) if text else ""
            if text.strip():
                got.append({"url": u, "text": text})
        out[e["id"]] = got
    return out, len(late)


def host_posts(events, now=None):
    """(the newest posts of the shows' hosts' Facebook and Instagram pages as social.post_pages lays them out, what the
    runs cost in USD). One run of `bp-shows-<kind>` (made the first time) on just those pages, back two days, capped at
    SHOW_CAP; it starts each run without waiting (a call that waits can be retried into a second paid run:
    what-not-to-try 2026-10-05), then waits for the runs, 5 minutes at most. A page set aside from the social list (hidden, skip, mirror) is
    left out, as the social read leaves it."""
    import social
    now = now or datetime.now(timezone.utc)
    hosts = {e["place_entry_id"] for e in events if e.get("place_entry_id")}
    pages = [p for p in social.all_pages(registry.find_root()) if p["entry_id"] in hosts
             and p["kind"] in ("facebook", "instagram") and not (p.get("hidden") or p.get("skip") or p.get("mirror"))]
    by_url, tasks, runs = {social.canon(p["url"]): p for p in pages}, None, []
    for kind in ("facebook", "instagram"):
        urls = list(dict.fromkeys(p["url"] for p in pages if p["kind"] == kind))  # a page on both lists once
        if not urls:
            continue
        tasks = tasks or social.by_name("/actor-tasks")
        actor, name = social.ACTORS[("busy", kind)][0], f"bp-shows-{kind}"
        task = tasks.get(name)
        tid = (task["id"] if task and social.on_actor(task, actor)
               else social.put_task(tasks, name, actor, {"options": {"timeoutSecs": 300}}))
        body = dict(social.actor_input(kind, urls, (now - timedelta(days=2)).strftime("%Y-%m-%dT%H:%M:%S")),
                    resultsLimit=SHOW_POSTS)
        runs.append((kind, social.api("POST", f"/actor-tasks/{tid}/runs?waitForFinish=0&maxTotalChargeUsd={SHOW_CAP:.2f}",
                                      body)["data"]))
    out, cost, stop = [], 0.0, monotonic() + 300
    for kind, r in runs:
        while r["status"] not in social.DONE and monotonic() < stop:
            r = social.api("GET", f"/actor-runs/{r['id']}?waitForFinish=30")["data"]
        r = social.api("GET", f"/actor-runs/{r['id']}")["data"]  # read again: the cost settles after the run ends
        cost += float(r.get("usageTotalUsd") or 0)
        if r["status"] == "SUCCEEDED":
            out += social.post_pages(kind, social.items(r["defaultDatasetId"]), by_url)[0]
        else:
            print(f"[parts] the {kind} read of the shows' hosts ended {r['status']}")
    return out, cost


def prepare(folder, db, today, read=polite, cap=MAX, minutes=FETCH_MINUTES, shows=None):
    """Lays out the helpers' batch and found.json (the Events sent, by key, and the step's line for the report). With
    `shows` (host_posts, or a fake), only the shows starting by tomorrow, with their hosts' newest posts."""
    for name in READINGS:  # an earlier prepare's answers: their keys were other Events'
        (folder.parent / name).unlink(missing_ok=True)
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    folder.mkdir(parents=True, exist_ok=True)
    try:
        db.rest("GET", "event_parts?select=id&limit=1")  # not applied yet: the morning goes on without this step
        listed, posts, cost = candidates(db, today), [], 0.0
        if shows:
            listed = [e for e in listed if is_show(e) and e["starts"].date() <= today + timedelta(SHOW_DAYS)]
            posts, cost = shows(listed) if listed else ([], 0.0)
        pages, late = pages_of(db, listed, read, minutes, posts) if listed else ({}, 0)
    except DbError as e:
        print(f"[parts] skipped: {' '.join(str(e).split())[:150]}")
        return []
    passed = [e for e in listed if more_times(e, pages.get(e["id"]))]
    events = passed[:cap]
    said = ((f"{len(listed)} shows today or tomorrow, {len(posts)} of their hosts' posts read for ${cost:.3f}, " if shows else
             f"{len(listed)} Events running or within {LOOKAHEAD} days, ") + f"{len(passed)} with a time besides their own start "
            f"and end, {len(events)} sent to the helpers, {len(passed) - len(events)} left by the cap for tomorrow"
            + (f"; {late} pages not fetched in {minutes} minutes, tried tomorrow" if late else ""))
    found = {}
    lines = []
    for i, e in enumerate(events, 1):
        key = f"p{i}"
        show = is_show(e)
        found[key] = {"id": e["id"], "title": e["title"], "starts": e["starts"].isoformat(), "ends": e["ends"].isoformat(),
                      "location": e.get("location"), "place_entry_id": e.get("place_entry_id"), "show": show,
                      "posts": {p["url"]: {"name": p["name"], "words": p.get("words") or ""} for p in posts
                                if p.get("entry_id") == e.get("place_entry_id")}}
        # A show's day counts from its start: a 1:30 PM show is a part of the concert listed at 7 PM.
        frm = datetime.combine(e["starts"].date(), time(0)) if show else e["starts"]
        lines.append(json.dumps({"event": key, "title": e["title"], "from": frm.isoformat(),
                                 "to": e["ends"].isoformat(), "place": e.get("location") or "",
                                 "pages": pages[e["id"]]}, ensure_ascii=False))
    (folder / "found.json.new").write_text(json.dumps({"today": str(today), "events": found, "line": f"- Parts: {said}"},
                                                      indent=1, ensure_ascii=False))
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


def take_down(part):
    """The migration line that takes a wrong part down: a migration takes no bound values, so each is quoted as a SQL
    literal and cast to its column's type."""
    q = lambda v: "'" + str(v).replace("'", "''") + "'"
    return (f"delete from public.event_parts where event_id = {q(part['event_id'])}::uuid"
            f" and starts_at = {q(part['starts_at'])}::timestamptz and title = {q(part['title'])};")


def clock(t):
    """A time as club_events.start_time writes it: "1:30 PM", "7 PM"."""
    return t.strftime("%-I:%M %p").replace(":00 ", " ")


def show_times(e, kept, why):
    """(the card's new start or None, a "Times disagree" line or None) for a show: its card starts at the first show
    both helpers found on its first day, only when they found its listed start too, so a card moves only earlier and only
    where the host's words hold both times. A time one helper alone found, or host's words that never name the listed
    start, is a "Times disagree" line, and the card stays."""
    listed = e["listed"].time()
    found = sorted({datetime.fromisoformat(p["starts_at"]).time() for p in kept
                    if p["starts_at"][:10] == e["listed"].date().isoformat()})
    alone = [w for w in why if w.startswith("only one helper")]
    if alone or found and listed != time(0) and listed not in found:
        return None, (f"- Times disagree: {e['title']}: the card says {clock(listed)}"
                      + (f", the host's words {', '.join(clock(t) for t in found)}" if found else "")
                      + "".join(f"; {w}" for w in alone) + "; the card stays until both helpers agree")
    return (found[0] if found and listed != time(0) and found[0] < listed else None), None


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
    if events and not all(f.exists() and f.read_text().strip() for f in files):
        lines = head + ["- Parts of Events: a helper gave no answers; tried again tomorrow"]
        done.save(lines)
        return lines
    readings = [answers_in(f.read_text()) for f in files]
    put, left = [], []
    for key, e in events.items():
        e = {**e, "starts": datetime.fromisoformat(e["starts"]), "ends": datetime.fromisoformat(e["ends"])}
        listed = run_.db.rest("GET", f"club_events?select=id,event_date,start_time,location,place_entry_id,title&status=eq.approved"
                                     f"&event_date=gte.{e['starts'].date()}&event_date=lte.{e['ends'].date()}"
                                     f"&id=neq.{e['id']}") or []
        a, b = readings[0].get(key, []), readings[1].get(key, [])
        if bool(a) != bool(b):  # one names parts, the other none: no agreement either way
            left.append(f"- {'Times disagree' if e.get('show') else 'No change'}: {e['title']}: one helper named parts, "
                        f"the other none; its parts left as they were")
            continue
        # A show's parts count from the start of its first day: its 1:30 PM show is a part of the one listed at 7 PM.
        e["listed"] = e["starts"]
        if e.get("show"):
            e["starts"] = datetime.combine(e["starts"].date(), time(0))
        kept, why = judge(e, a, b, listed)
        start, disagree = show_times(e, kept, why) if e.get("show") else (None, None)
        posts = [(p["source_url"], e.get("posts", {}).get(p["source_url"])) for p in kept]
        posts = dict((u, w) for u, w in posts if w)
        if not dry_run:
            # The new parts first, then the old ones away: a write that fails leaves the Event its old parts.
            stamp = datetime.now(timezone.utc).isoformat()
            if kept:
                run_.db.rest("POST", "event_parts?on_conflict=event_id,starts_at,title",
                             [{**p, "found_at": stamp} for p in kept], prefer="resolution=merge-duplicates,return=minimal")
            if posts:  # the post a kept part quotes, saved as the host's words: the next morning reads it in its place
                run_.db.rest("POST", "event_mentions?on_conflict=event_id,source_name,source_url",
                             [{"event_id": e["id"], "source_name": w["name"], "source_url": u, "trust": "official",
                               "sure": True, "host_words": w["words"]} for u, w in posts.items()],
                             prefer="resolution=merge-duplicates,return=minimal")
            run_.db.rest("DELETE", f"event_parts?event_id=eq.{urllib.parse.quote(e['id'])}"
                                   f"&found_at=lt.{urllib.parse.quote(stamp)}", prefer="return=minimal")
            if start:
                run_.db.rest("PATCH", f"club_events?id=eq.{urllib.parse.quote(e['id'])}", {"start_time": clock(start)},
                             prefer="return=minimal")
        for p in kept:
            put.append(f"- Part: {e['title']}: {p['title']}, {p['starts_at'][:16].replace('T', ' ')}"
                       + (f" (the listed Event {p['same_as']})" if p["same_as"] else "")
                       + f", from {p['source_url']}: \"{p['source_line']}\". Wrong? Take it down with a migration: {take_down(p)}"
                       + (" (dry run: nothing written)" if dry_run else ""))
        if start:
            left.append(f"- Card start: {e['title']}: {clock(e['listed'].time())} to {clock(start)}, its first show"
                       + (" (dry run: nothing written)" if dry_run else ""))
        if posts:
            left.append(f"- Host's words kept with {len(posts)} mention{'s' * (len(posts) > 1)} of {e['title']}"
                       + (" (dry run: nothing written)" if dry_run else ""))
        left += ([disagree] if disagree else []) + [f"- No part: {e['title']}: {w}" for w in why]
    lines = head + ([f"- Parts of Events: {len(put)}"] + put if put else []) + left
    done.save(lines)
    return lines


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
        ok([m for m, p, b in w] == ["POST", "DELETE", "DELETE"] and w[0][2][0]["same_as"] == "e9"
           and "event_id=eq.e1" in w[1][1] and "found_at=lt." in w[1][1] and "event_id=eq.e3" in w[2][1],
           f"each Event read gets its new parts written, then its old ones taken away (a failed write never empties "
           f"it), a found one pointing at the listed Event: {w}")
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
    # post at 10 AM on its day. The noon read of the shows' hosts finds it, and the card starts at the first show.
    prep = {"id": "c1", "title": "Upper School Christmas Concert", "what": "Concert", "event_date": "2026-12-07",
            "start_time": "7 PM", "end_at": None, "all_day": False, "location": "Great Hall",
            "place_entry_id": "st-johns-prep", "source_url": "https://sjprep.net/concert"}
    bingo = dict(prep, id="c2", title="Bingo Night", what="Bingo", place_entry_id="legion", source_url="https://legion.example/")
    musical = dict(prep, id="c3", title="Spring Musical", what="Musical", event_date="2026-12-12")
    post = {"url": "https://www.facebook.com/SaintJohnsPrepMN/posts/pfbid0", "entry_id": "st-johns-prep",
            "name": "St. John's Prep", "words": "This afternoon & tonight: Join us for our annual upper school Christmas "
            "Concert on December 7 at 1:30pm 7:00pm.",
            "text": "St. John's Prep posted this on Facebook on Monday, December 7:\n\nThis afternoon & tonight: Join us for "
                    "our annual upper school Christmas Concert on December 7 at 1:30pm 7:00pm."}
    hosts_read = []
    shows = lambda evs: hosts_read.append([e["id"] for e in evs]) or ([post], 0.0036)
    on_day = {"event_parts": [], "club_events?select=id,title": [prep, bingo, musical], "event_mentions": [],
              "sources": [], "club_events?select=id,event_date": []}
    site = {"https://sjprep.net/concert": "Christmas Concert, December 7 at 7:00pm", "https://legion.example/": "Bingo 6 PM, 8 PM"}
    ok(is_show(prep) and is_show(musical) and not is_show(bingo) and not is_show({"what": "Playgroup"})
       and is_show({"title": "Fall Play"}), "a concert, a musical, a play are shows; bingo and a playgroup are not")
    afternoon = {"event": "p1", "title": "Afternoon show", "day": "2026-12-07", "start": "1:30 PM", "end": "",
                 "page": post["url"], "quote": "Christmas Concert on December 7 at 1:30pm 7:00pm."}
    evening = dict(afternoon, title="Evening show", start="7 PM")
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=on_day))
        out = io.StringIO()
        with redirect_stdout(out):
            got = prepare(folder / "parts", r.db, date(2026, 12, 7), site.get, shows=shows)
        batch = [json.loads(l) for l in (folder / "parts" / "batch.txt").read_text().splitlines()]
        ok(hosts_read == [["c1"]] and [e["id"] for e in got] == ["c1"] and batch[0]["from"] == "2026-12-07T00:00:00"
           and any(p["url"] == post["url"] and "1:30pm 7:00pm" in p["text"] for p in batch[0]["pages"]),
           f"the shows of today and tomorrow only, their hosts' posts read, a show's day counted from its start: "
           f"{hosts_read} {batch}")
        ok("1 shows today or tomorrow, 1 of their hosts' posts read for $0.004" in out.getvalue(), f"its line: {out.getvalue()}")
        (folder / "parts.jsonl").write_text(json.dumps(afternoon) + "\n" + json.dumps(evening) + "\n")
        (folder / "parts-2.jsonl").write_text(json.dumps(dict(afternoon, title="Matinee")) + "\n" + json.dumps(evening) + "\n")
        r.db.calls.clear()
        dry = keep(r, dry_run=True)
        ok(not r.db.writes() and any("Card start: Upper School Christmas Concert: 7 PM to 1:30 PM" in l and "dry run" in l
                                    for l in dry), f"a dry run says the card's new start and writes nothing: {dry}")
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=on_day))
        lines = keep(r)
        w = r.db.writes()
        ok([(m, p.split("?")[0]) for m, p, _ in w] == [("POST", "event_parts"), ("POST", "event_mentions"),
                                                       ("DELETE", "event_parts"), ("PATCH", "club_events")]
           and [p["starts_at"] for p in w[0][2]] == ["2026-12-07T13:30:00-06:00", "2026-12-07T19:00:00-06:00"]
           and w[1][2] == [{"event_id": "c1", "source_name": "St. John's Prep", "source_url": post["url"], "trust": "official",
                            "sure": True, "host_words": post["words"]}]
           and w[3][1] == "club_events?id=eq.c1" and w[3][2] == {"start_time": "1:30 PM"},
           f"the Prep's day-of post makes two parts, its words kept on a mention, and a 1:30 PM card start: {w}")
        ok(lines[1] == "- Parts of Events: 2" and not any("Times disagree" in l for l in lines), f"the report: {lines}")

        (folder / "parts-2.jsonl").write_text(json.dumps(evening) + "\n")
        r = Run(folder, date(2026, 12, 7), FakeDb(answers=on_day))
        r.part("parts/kept.json").path.unlink()
        lines = keep(r)
        ok(not r.db.writes("club_events") and any(l.startswith("- Times disagree: Upper School Christmas Concert: the card "
                                                              "says 7 PM, the host's words 7 PM; only one helper found") for l in lines),
           f"a show time one helper alone found: a Times disagree line, the card stays: {lines}")
    e = {"title": "Concert", "listed": datetime(2026, 12, 7, 19)}
    one = [{"starts_at": "2026-12-07T13:30:00-06:00"}]
    ok(show_times(e, one, [])[0] is None and "the card says 7 PM, the host's words 1:30 PM" in show_times(e, one, [])[1],
       "host's words that never name the listed start: the card stays, Times disagree")
    ok(show_times(dict(e, listed=datetime(2026, 12, 7)), one, []) == (None, None), "an all-day show's card never moves")

    failed = [why for good_, why in checks if not good_]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "shows", "keep"])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from morning_run import Run
    r = Run(registry.find_root() / ".runs" / "morning", datetime.now(LOCAL).date(), run.Supabase())
    if a.step == "prepare":
        prepare(r.folder / "parts", r.db, r.today)
    elif a.step == "shows":
        prepare(r.folder / "parts", r.db, r.today, shows=host_posts)
    elif a.step == "keep":
        print("\n".join(keep(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
