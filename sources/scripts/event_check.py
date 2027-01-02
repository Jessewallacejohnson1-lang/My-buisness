#!/usr/bin/env python3
"""
event_check.py: a new Event is checked before neighbors see it (BP app watch-every-place 92; Jesse, 2026-12-31: "I would
prefer that these all have a thorough check before they are posted").

The writer saves a new Event `pending` with no `review_reason` (write_judged.waits): it waits. `prepare` lays out the
waiting Events, the soonest first, each beside its host's own words: its page, the pages that named it, its host's watched
pages (event_parts.pages_of, from the copies the morning already read), its post's saved words and pictures, and for a game
its school's schedule. Two helpers read each one on their own and answer seven PARTS (sources/models/event-check.md).
`keep` puts an Event live only when both say every part is right (Two-checks, `both`); any other stays hidden, and the
report names it with why. When both call the host wrong and name the same one, and it has a page, the Event gets that host
and its host counts as right (BP app right-host). An Event whose host has no page in the app is held before any helper reads it, and looked at
again the next time. No answers, or a step that fails, leaves the Events waiting; those already live stay live.

A held Event (`checked_at` set) is read again the morning after it came, in its last SOON days, and every AGAIN days. A
person puts one live by hand with BP app's `takeout.py back <id>`.

  python3 sources/scripts/event_check.py prepare           after `morning.py save`
  python3 sources/scripts/event_check.py page <url>        one more page of a host's, politely, for a helper
  python3 sources/scripts/event_check.py keep [--dry-run]  a social check's, and the map points of what is live now (a
                                                           morning's is `morning.py checked`, its finish fills the points)
  python3 sources/scripts/event_check.py --selftest
"""

import argparse
import json
import os
import shutil
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from time import monotonic

sys.path.insert(0, str(Path(__file__).resolve().parent))
import event_parts  # noqa: E402
import main_source  # noqa: E402
import registry  # noqa: E402
import run  # noqa: E402
import spots  # noqa: E402
import write_judged  # noqa: E402
from batch import json_lines  # noqa: E402
from db import DbError, every_row  # noqa: E402
from read_events import LOCAL  # noqa: E402
from towns import DEFAULT  # noqa: E402
from two_checks import agree, as_yes, record_rest, told  # noqa: E402

PARTS = ("real", "host", "when", "place", "link", "open", "single")
READINGS = ("event-check.jsonl", "event-check-2.jsonl")  # the two helpers' answers, in the run's folder
MOST = 60       # Events checked a run, the soonest first; the rest wait for the next one
BATCH = 6       # Events a helper reads, each with its pages
GAMES = 15      # games a helper reads: each only has its schedule's line
PAGES = 4       # pages laid out for an Event: its own first, then who named it, then its host's
SOON = 3        # days before its day a held Event is read again each morning
AGAIN = 7       # days until any other held Event is read again
ALIKE = 8       # other Events that day it may be a copy of
WAITING = "status=eq.pending&review_reason=is.null&submitted_by=is.null&club_id=is.null&kind=eq.event&cancelled_at=is.null"
ROW = ("id,title,event_date,start_time,end_at,all_day,location,place_entry_id,source_name,source_url,source_uid,sport,"
       "team_ids,meet_teams,price,ages,created_at,checked_at")


def waiting(db, today):
    """Every Event waiting for its check that isn't over, the soonest first."""
    rows = every_row(db, f"club_events?select={ROW}&{WAITING}&or=(event_date.gte.{today},end_at.gte.{today})&order=event_date,id")
    return [{**r, "starts": s, "ends": e} for r in rows for s, e in [event_parts.span(r)]]


def due(row, today, social=False):
    """Whether this run reads it. One never answered, always. A held one in the morning only: the morning after it came
    (a social check's answer is in no report), in its last SOON days, and every AGAIN days."""
    if not row.get("checked_at"):
        return True
    ago = lambda stamp: today - datetime.fromisoformat(str(stamp).replace("Z", "+00:00")).astimezone(LOCAL).date()
    return not social and (ago(row["created_at"]) <= timedelta(1) or row["starts"].date() <= today + timedelta(SOON)
                           or ago(row["checked_at"]) >= timedelta(AGAIN))


def of_a_schedule(row):
    """Whether it is a game or a school's meet: its school's schedule says it whole, and the card names its teams."""
    return write_judged.is_game(row) or bool(row.get("meet_teams"))


def hosts_of(db, ids):
    """{id: (the host its card will show or None, whether that is the building it is at)}, by the card's own rule
    (public.waiting_hosts). {} before that function is live: the helpers then judge the source's name."""
    try:
        got = db.rest("POST", "rpc/waiting_hosts", {"p_ids": ids}) or []
    except DbError as e:
        print(f"[event check] hosts not read: {' '.join(str(e).split())[:150]}")
        return {}
    return {r["id"]: (r["host"], r["at_venue"]) for r in got}


def schedule(folder, uid):
    """The line a feed gave this morning for an Event, by its id: the host's own calendar or a school's schedule."""
    f = folder / "feeds.jsonl"
    it = next((i for i in json_lines(f.read_text() if f.exists() else "") if str(i.get("source_uid")) == str(uid)), None)
    return it and {k: it[k] for k in ("title", "start", "end", "all_day", "place", "blurb", "game", "source_name", "source_url") if it.get(k)}


def pictures(folder, url):
    """The pictures a social check saved from the Event's own post, for the helpers to open."""
    f = folder / "pages.json"
    page = next((p for p in (json.loads(f.read_text()) if f.exists() else []) if p.get("file") and p.get("url")
                 and write_judged.same_link(p["url"], url)), None) if url else None
    return sorted(str(x) for x in (folder / "pictures").glob(f"{page['file']}-*.jpg")) if page else []


def alike(row, others):
    """The other Events that day it may be a copy of: a word of its title, its place or a team of its own."""
    want, mine = event_parts.words(row["title"]), set(row.get("team_ids") or [])
    near = [o for o in others if o["id"] != row["id"] and o["event_date"] == row["event_date"]
            and (want & event_parts.words(o["title"]) or mine & set(o.get("team_ids") or [])
                 or o.get("location") and o["location"] == row.get("location"))]
    return [{k: o.get(k) for k in ("title", "start_time", "location", "source_name")} for o in near[:ALIKE]]


def day_said(row):
    """Its days as a helper reads them: "Sat 2027-01-09", or "Sat 2027-01-09 to Sun 2027-01-10"."""
    first, last = row["starts"].date(), (row["ends"] - timedelta(hours=6)).date()
    return f"{first:%a %Y-%m-%d}" + (f" to {last:%a %Y-%m-%d}" if last > first else "")


def prepare(run_, read=event_parts.polite, fetch=main_source.fetch):
    folder, db, today = run_.folder / "event-check", run_.db, run_.today
    for name in READINGS:  # an earlier run's answers: other Events'
        (run_.folder / name).unlink(missing_ok=True)
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    social = bool(run_.summary().get("run")) if (run_.folder / "prepare.json").exists() else False
    every = waiting(db, today)
    asked = [r for r in every if due(r, today, social)]
    hosts = hosts_of(db, [r["id"] for r in asked]) if asked else {}
    # A game is its teams': the seven schools with no page still show their games (game-card, BP app watch-every-place 86).
    bare = [r for r in asked if hosts and not of_a_schedule(r) and not hosts.get(r["id"], (None,))[0]]
    rows = [r for r in asked if r not in bare]
    left, rows = rows[MOST:], rows[:MOST]
    plays, others = [r for r in rows if of_a_schedule(r)], [r for r in rows if not of_a_schedule(r)]
    minutes = max(0.0, (run_.stop - monotonic()) / 60) if run_.stop else event_parts.FETCH_MINUTES
    pages, late = event_parts.pages_of(db, others, read, minutes) if others else ({}, 0)
    feeds = main_source.bound_feeds(db) if plays else []
    days = ",".join(sorted({str(r["event_date"]) for r in rows}))
    same_day = every_row(db, "club_events?select=id,title,event_date,start_time,location,source_name,team_ids&kind=eq.event"
                             f"&status=in.(approved,pending,waiting_logo)&cancelled_at=is.null&event_date=in.({days})&order=id") if rows else []
    kept = {}
    once = lambda url: kept[url] if url in kept else kept.setdefault(url, fetch(url))  # a school's export serves all its games

    def laid(r):
        listed = schedule(run_.folder, r["source_uid"])
        if not listed and (own := main_source.listing(r, once, feeds)):
            listed = {k: str(v) for k, v in own.items() if v}
        host, at_venue = hosts.get(r["id"], (None, False))
        out = {"id": r["id"], "title": r["title"], "host_shown": host or r["source_name"], "source": r["source_name"],
               "day": day_said(r), "start": "all day" if r["all_day"] else r["start_time"] or "", "place": r["location"] or "",
               "ends": f"{r['ends']:%-I:%M %p}" if r.get("end_at") else "", "price": r.get("price") or "", "ages": r.get("ages") or "",
               "link": r["source_url"] or "", "listing": listed or None, "like": alike(r, same_day)}
        if at_venue and not of_a_schedule(r):
            out["host_note"] = "the building it is at: the app knows no page for its source"
        if not of_a_schedule(r):
            out["pages"] = [{"url": p["url"], "text": p["text"]} for p in pages.get(r["id"], [])[:PAGES]]
            out["pictures"] = pictures(run_.folder, r["source_url"])
        return out
    n = 0
    for group, size in ((others, BATCH), (plays, GAMES)):
        for i in range(0, len(group), size):
            n += 1
            (folder / f"batch-{n}.txt").write_text("\n".join(json.dumps(laid(r), ensure_ascii=False) for r in group[i:i + size]) + "\n")
    line = lambda r: {"game": of_a_schedule(r), **{k: r.get(k) for k in ("id", "title", "event_date", "start_time", "end_at", "all_day",
                                                                          "location", "source_name", "checked_at")}}
    (folder / "events.json").write_text(json.dumps({"asked": [line(r) for r in rows], "bare": [line(r) for r in bare], "left": len(left),
                                                    "older": sum(not due(r, today, social) for r in every)}, indent=1, ensure_ascii=False))
    print(f"[event check] {len(rows)} new Events to check in {n} batches ({folder}), {len(bare)} held for a host with no page, "
          f"{len(left)} past the {MOST} a run" + (f"; {late} pages not reached in time" if late else ""))


def answers_in(text):
    """{Event id: {part: (yes, why)}} for each of a helper's lines that answers every part; a line that doesn't is none."""
    out = {}
    for a in json_lines(text):
        if isinstance(a.get("id"), str) and all(isinstance(a.get(p), list) and a[p] and isinstance(a[p][0], str) for p in PARTS):
            out[a["id"]] = {p: (as_yes(a[p][0]), " ".join(str(a[p][1]).split()) if len(a[p]) > 1 else "") for p in PARTS}
    return out


def hosts_in(text):
    """{Event id: the host a helper names where it calls the shown one wrong, as the registry names it}."""
    out = {}
    for a in json_lines(text):
        said = a.get("host")
        if isinstance(a.get("id"), str) and isinstance(said, list) and len(said) > 2 and isinstance(said[2], str) and not as_yes(said[0]):
            entry = write_judged.entry_at(write_judged.places().get(write_judged.place_key(said[2])))
            if entry:
                out[a["id"]] = entry["_name"]
    return out


def right_hosts(db, events, first, second, record=None, dry_run=False):
    """{Event id: its host now}: both helpers name the same other host, and the app has a page for it. Only the name
    changes; the next read still finds the Event by its listing's id (write_judged.lister). Never a game's or a meet's."""
    out = {}
    for e in events:
        if e["id"] not in first or e["id"] not in second or e.get("game"):
            continue
        name = agree("Who puts this Event on?", e["id"], told(first[e["id"]], second[e["id"]]), settle="same", agent="event-check", record=record)
        if not name or name == e["source_name"]:
            continue
        try:
            if dry_run or write_judged.right_host(db, e, name) == "changed":
                out[e["id"]] = name
        except DbError as err:
            print(f"[event check] {e['title']} stays under {e['source_name']}: {' '.join(str(err).split())[:150]}")
    return out


def settle(events, first, second, record=None):
    """(the ids to put live, {id: why it waits}, the ids with fewer than two whole answers)."""
    live, held, silent = [], {}, []
    for e in events:
        both = [a[e["id"]] for a in (first, second) if e["id"] in a]
        if len(both) < 2:
            silent.append(e["id"])
            continue
        if agree("Is every part of this Event right?", e["id"], told(*(all(yes for yes, _ in b.values()) for b in both)),
                 settle="both", agent="event-check", record=record):
            live.append(e["id"])
            continue
        why = []
        for p in PARTS:
            said = [b[p][1] for b in both if not b[p][0]]
            if said:
                why.append(f"{p} ({'both helpers' if len(said) == 2 else 'one helper'}): {said[0][:160]}")
        held[e["id"]] = "; ".join(why)
    return live, held, silent


def keep(run_, dry_run=False):
    """Puts live what both helpers called right; the report's lines. Anything that breaks is one line, and the Events wait."""
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[event check] failed, new Events wait: {' '.join(str(e).split())[:300]}"]


def kept_lines(run_, dry_run):
    """Saved once written, so a second call writes nothing again."""
    folder = run_.folder / "event-check"
    if not (folder / "events.json").exists():
        n = sum(not r.get("checked_at") for r in waiting(run_.db, run_.today))
        return [f"[event check] did not run: {n} new Events wait, not in the app yet"] if n else []
    done = run_.part(f"event-check/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    laid = json.loads((folder / "events.json").read_text())
    texts = [f.read_text() if f.exists() else "" for f in (run_.folder / n for n in READINGS)]
    first, second = map(answers_in, texts)
    splits = []
    renamed = right_hosts(run_.db, laid["asked"], *map(hosts_in, texts), splits.append, dry_run)
    for said_by in (first, second):
        for i in renamed.keys() & said_by.keys():
            said_by[i]["host"] = (True, "")
    live, held, silent = settle(laid["asked"], first, second, splits.append)
    if not dry_run:
        if live:  # the writer's own door: it takes only a waiting Event, and a game still waits for its logos (game-card 16)
            run_.db.rest("POST", "rpc/apply_judged", {**{k: [] for k in write_judged.KEYS}, "p_upgrades": live})
        if held:
            run_.db.rest("PATCH", f"club_events?id=in.({','.join(held)})&{WAITING}",
                         {"checked_at": datetime.now(timezone.utc).isoformat()}, prefer="return=minimal")
        record_rest(run_.db, splits)
    by_id = {e["id"]: e for e in laid["asked"] + laid["bare"]}
    why = {**held, **{e["id"]: f"host (no page in the app): {e['source_name']}" for e in laid["bare"]}}
    lines = [f"[event check] {len(live)} of {len(laid['asked']) + len(laid['bare'])} Events checked are live, {len(why)} wait"
             + (" (dry run: nothing written)" if dry_run else "")]
    lines += [f"- Its own host now: {said(by_id[i])} ({name}, was {by_id[i]['source_name']})" for i, name in renamed.items()]
    lines += [f"- {len(silent)} Events wait: two whole answers never came"] * bool(silent)
    lines += [f"- {laid['left']} more wait for the next check"] * bool(laid["left"])
    lines += [f"- {laid['older']} held on earlier mornings still wait"] * bool(laid["older"])
    lines += ["Waiting, not in the app:"] * bool(why) + [f"- {said(by_id[i])} ({i[:8]}): {w}" for i, w in why.items()]
    done.save(lines)
    return lines


def keep_social(run_, dry_run=False, fill=spots.fill):
    """`keep`, then the map points the morning's finish gives its own Events: one that goes live at midday had no map until
    the next morning (BP app watch-every-place 99). A fill that breaks is one line, and the Events stay live."""
    lines = keep(run_, dry_run)
    if dry_run:
        return lines
    try:
        return lines + fill(run_.db, run_.today, True)[:1]
    except Exception as e:
        return lines + [f"[event check] map points failed, a new Event has no map until the morning: {' '.join(str(e).split())[:200]}"]


def said(row):
    """One Event as the report says it (morning.new_event)."""
    day = date.fromisoformat(str(row["event_date"])[:10])
    return " · ".join(x for x in (f"{day:%a %b} {day.day}", "all day" if row["all_day"] else row["start_time"], row["title"],
                                  row["location"]) if x)


def selftest():
    import contextlib, io, tempfile
    from morning_run import FakeDb, Run
    checks = []
    ok = lambda good, why: checks.append((bool(good), why))
    today = date(2027, 1, 2)
    row = lambda i, title, day="2027-01-09", **kw: {
        "id": i * 8, "title": title, "event_date": day, "start_time": "7 PM", "end_at": None, "all_day": False,
        "location": "Church of St. Joseph", "place_entry_id": "church", "source_name": "Church of Saint Joseph",
        "source_url": f"https://church.example/{i}", "source_uid": f"page:{i}", "sport": None, "team_ids": None, "price": None,
        "ages": None, "created_at": "2027-01-02T11:00:00+00:00", "checked_at": None, **kw}
    rows = [row("a", "Fish Fry"), row("b", "Lions Meeting", source_name="Lions Club"),
            row("c", "Sartell vs ROCORI", source_uid="mshsl:1", sport="Boys Hockey", team_ids=["sartell", "rocori"]),
            row("d", "Craft Fair", "2027-02-20", checked_at="2027-01-01T11:00:00+00:00", created_at="2026-12-20T11:00:00+00:00")]
    hosts = {"a" * 8: ("Church of St. Joseph", False), "b" * 8: (None, False), "c" * 8: (None, False), "d" * 8: ("Church of St. Joseph", False)}

    ok(of_a_schedule(rows[2]) and of_a_schedule({**rows[0], "title": "Albany Quad: Wrestling", "meet_teams": ["albany"]}) and not of_a_schedule(rows[0]),
       "a school's meet is checked as a game is, page or no page")

    # Which held Event is read again, and when.
    held = lambda day, checked, created="2026-12-20": {**row("h", "Held", day), "created_at": f"{created}T18:00:00+00:00",
                                                       "checked_at": f"{checked}T18:00:00+00:00", "starts": datetime.fromisoformat(f"{day}T19:00")}
    ok(not due(held("2027-02-20", "2027-01-01"), today) and due(held("2027-02-20", "2026-12-26"), today)
       and due(held("2027-01-05", "2027-01-01"), today) and due(held("2027-02-20", "2027-01-01", "2027-01-01"), today)
       and not due(held("2027-01-05", "2026-12-20"), today, social=True) and due({"checked_at": None}, today, social=True),
       "a held Event is read again the morning after it came, in its last 3 days and each week; a social check reads only new ones")

    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={f"club_events?select={ROW}": rows, "club_events?select=id,title": rows + [row("z", "Friday Fish Fry")],
                             "rpc/waiting_hosts": [{"id": i, "host": h, "at_venue": v} for i, (h, v) in hosts.items()],
                             "event_mentions": [], "sources?select=entry_id": [{"entry_id": "church", "url": "https://church.example/calendar"}]})
        r = Run(Path(tmp) / "morning", today, db)
        r.folder.mkdir()
        r.prepared({"today": str(today)})
        (r.folder / "feeds.jsonl").write_text(json.dumps({"source_uid": "mshsl:1", "title": "Sartell vs ROCORI", "start": "2027-01-09T19:00", "place": "Bernick's"}))
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            prepare(r, read=lambda url: f"Fish Fry, Saturday January 9, 7 PM at {url}", fetch=lambda url: "")
        batches = [list(json_lines(f.read_text())) for f in sorted((r.folder / "event-check").glob("batch-*.txt"))]
        ok([[e["id"] for e in b] for b in batches] == [["a" * 8], ["c" * 8]] and "2 new Events to check in 2 batches" in out.getvalue(),
           f"an Event with no host's page and one held yesterday go to no helper; games have their own batch: {batches} {out.getvalue()}")
        fish, match = batches[0][0], batches[1][0]
        ok(fish["day"] == "Sat 2027-01-09" and fish["host_shown"] == "Church of St. Joseph" and [p["url"] for p in fish["pages"]]
           == ["https://church.example/a", "https://church.example/calendar"] and [o["title"] for o in fish["like"]][-1] == "Friday Fish Fry",
           f"an Event comes with its day, its host, its pages and those it may be a copy of: {fish}")
        ok(match["listing"]["place"] == "Bernick's" and "pages" not in match, f"a game comes with its school's line only: {match}")

        whole = lambda i, **no: json.dumps({"id": i * 8, **{p: ["agree", "seen"] for p in PARTS}, **{p: ["disagree", w] for p, w in no.items()}})
        (r.folder / READINGS[0]).write_text(whole("a") + "\n" + whole("c", when="The schedule says 5 PM") + "\n")
        (r.folder / READINGS[1]).write_text(whole("a") + "\n" + whole("c") + "\n" + '{"id": "x", "real": ["agree"]}\n')
        dry = keep(r, dry_run=True)
        ok(not db.writes("club_events") and not db.writes("rpc/apply_judged") and "nothing written" in dry[0], f"a dry run writes nothing: {dry}")
        lines = keep(r)
        up = db.writes("rpc/apply_judged")
        ok(len(up) == 1 and up[0][2] == {"p_events": [], "p_mentions": [], "p_upgrades": ["a" * 8], "p_news": [], "p_cancelled": [], "p_restored": []},
           f"only the one both helpers call right goes live, through the writer's own door: {up}")
        marked = db.writes("club_events")
        ok(len(marked) == 1 and f"id=in.({'c' * 8})&status=eq.pending" in marked[0][1] and set(marked[0][2]) == {"checked_at"},
           f"the held one is marked as checked and nothing else: {marked}")
        ok(lines == ["[event check] 1 of 3 Events checked are live, 2 wait", "- 1 held on earlier mornings still wait", "Waiting, not in the app:",
                     "- Sat Jan 9 · 7 PM · Sartell vs ROCORI · Church of St. Joseph (cccccccc): when (one helper): The schedule says 5 PM",
                     "- Sat Jan 9 · 7 PM · Lions Meeting · Church of St. Joseph (bbbbbbbb): host (no page in the app): Lions Club"],
           "the report says how many are live, and names each that waits with why:\n" + "\n".join(lines))
        ok(keep(r) == lines and len(db.writes("rpc/apply_judged")) == 1, "called again it writes nothing again")

        # A social check's Events get their map point with it, not the next morning (watch-every-place 99); a fill that
        # breaks is one line, and what went live stays live.
        r3 = Run(Path(tmp) / "social", today, FakeDb())
        (r3.folder / "event-check").mkdir(parents=True)
        (r3.folder / "event-check" / "events.json").write_text(json.dumps({"asked": [rows[0]], "bare": [], "left": 0, "older": 0}))
        for name in READINGS:
            (r3.folder / name).write_text(whole("a") + "\n")
        asked = []
        fill = lambda *a: asked.append((a, len(r3.db.writes("rpc/apply_judged")))) or ["- Map spots: set 1, 9 placed", "- New spots: 1"]
        def broken_fill(*a):
            raise DbError("PATCH", "club_events", 503, "busy")
        ok(len(keep_social(r3, True, fill)) == 1 and not asked, "a dry run asks for no map points")
        lines = keep_social(r3, False, fill)
        ok(asked == [((r3.db, today, True), 1)] and lines == ["[event check] 1 of 1 Events checked are live, 0 wait", "- Map spots: set 1, 9 placed"],
           f"its map points are filled once it is live, in one line: {asked} {lines}")
        lines = keep_social(r3, False, broken_fill)
        ok(len(lines) == 2 and lines[1].startswith("[event check] map points failed") and "busy" in lines[1], f"a fill that breaks is one line: {lines}")

        # Both call the host wrong and name the same one, which has a page: the Event gets it and goes live. Two names, or
        # one the app has no page for: it waits, as it was.
        show, K = row("s", "High School Musical Jr.", source_name="Apollo High School"), "Kennedy Community School"
        wrong = lambda who, i="s": json.dumps({"id": i * 8, **{p: ["agree", "seen"] for p in PARTS}, "host": ["disagree", "Kennedy Theater presents it", *who]})
        for a, b, now in (([K], ["Kennedy Theater"], K), ([K], ["District 742"], None), ([K], [], None), (["Nobody Knows Them"],) * 2 + (None,),
                          (["Episcopal House of Prayer"],) * 2 + (None,)):
            db2 = FakeDb(answers={"rpc/right_host": lambda m, path, body: "changed" if body["p_now"] == K else "no page"})
            r2 = Run(Path(tmp) / f"host-{len(checks)}", today, db2)
            (r2.folder / "event-check").mkdir(parents=True)
            (r2.folder / "event-check" / "events.json").write_text(json.dumps({"asked": [show], "bare": [], "left": 0, "older": 0}))
            for name, who in zip(READINGS, (a, b)):
                (r2.folder / name).write_text(wrong(who) + "\n")
            lines, wrote = keep(r2), [b for _, _, b in db2.writes("rpc/right_host")]
            if now:
                ok(wrote == [{"p_event": "s" * 8, "p_was": "Apollo High School", "p_now": K}] and db2.writes("rpc/apply_judged")[0][2]["p_upgrades"] == ["s" * 8]
                   and lines[1] == "- Its own host now: Sat Jan 9 · 7 PM · High School Musical Jr. · Church of St. Joseph "
                                   "(Kennedy Community School, was Apollo High School)", f"both name Kennedy: {lines} {wrote}")
            else:
                ok(not any(w["p_now"] == K for w in wrote) and not db2.writes("rpc/apply_judged") and "host (both helpers)" in lines[-1],
                   f"no one host with a page: {a} {b} {lines} {wrote}")
        both = {show["id"]: K}
        def broken(*a):
            raise DbError("POST", "rpc/right_host", 503, "busy")
        with contextlib.redirect_stdout(io.StringIO()) as out:
            ok(right_hosts(FakeDb(answers={"rpc/right_host": broken}), [show], both, both) == {} and "stays under Apollo" in out.getvalue(),
               "a host the database couldn't change is a line, and the check goes on")
        db2 = FakeDb(answers={"rpc/right_host": "changed"})
        ok(right_hosts(db2, [{**show, "game": True}], both, both) == {} and not db2.writes(), "a game's or a meet's host is never changed")

        # The helpers never answered, or the step never ran: the Events wait, and the report says so.
        shutil.rmtree(r.folder / "event-check")
        ok(keep(r) == ["[event check] did not run: 3 new Events wait, not in the app yet"], f"a check that never ran is a line: {keep(r)}")
        with contextlib.redirect_stdout(io.StringIO()):
            prepare(r, read=lambda url: "", fetch=lambda url: "")
        lines = keep(r)
        ok("- 2 Events wait: two whole answers never came" in lines and len(db.writes("rpc/apply_judged")) == 1,
           f"an earlier run's answers are gone, and no answer puts nothing live: {lines}")
        # Before the database has waiting_hosts, nothing is held for its host by the script: the helpers judge it.
        def refused(*a):
            raise DbError("POST", "rpc/waiting_hosts", 404, "no such function")
        db.answers["rpc/waiting_hosts"] = refused
        with contextlib.redirect_stdout(io.StringIO()) as out:
            prepare(r, read=lambda url: "", fetch=lambda url: "")
        ok("3 new Events to check" in out.getvalue() and "0 held for a host" in out.getvalue(), out.getvalue())

    ok(answers_in('{"id": "a", "real": ["agree", "x"]}\nnot json') == {}, "a line without all seven parts is no answer")
    one = {"id": "a"}
    yes, no = ({"a": {p: (v, "w") for p in PARTS}} for v in (True, False))
    ok(settle([one], yes, no)[1]["a"].startswith("real (one helper): w") and "both helpers" in settle([one], no, no)[1]["a"]
       and settle([one], yes, {}) == ([], {}, ["a"]) and settle([one], yes, yes) == (["a"], {}, []),
       "one no holds it, one missing answer leaves it waiting, two yeses put it live")
    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "page", "keep"])
    ap.add_argument("url", nargs="?")
    ap.add_argument("--today", help="YYYY-MM-DD; default today in Chicago")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from morning_run import Run
    today = date.fromisoformat(a.today) if a.today else datetime.now(LOCAL).date()
    folder = registry.find_root() / ".runs" / "morning"
    # The copies the morning read, Church Center's included (run.read_page): a page is fetched once a morning.
    os.environ.setdefault("PAGE_CACHE", str(folder.parent / f"pages-{today}"))
    if a.step == "page":
        try:
            print(event_parts.polite(a.url or "")[:8000])
        except Exception as e:
            print(f"not read: {' '.join(str(e).split())[:200]}")
        return
    r = Run(folder, today, run.Supabase(), DEFAULT)
    if a.step == "prepare":
        prepare(r)
    elif a.step == "keep":
        print("\n".join(keep_social(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
