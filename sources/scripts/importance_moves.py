#!/usr/bin/env python3
"""
importance_moves.py: importance moves each morning (BP app feed-learns 08; Jesse, 2026-11-22 and 2026-11-29). What the Town
acts on rises, what nobody acts on falls.

Each card of the next 14 days that has a level (an Event, or News the Town feed still shows) carries the signals it had when
its level was last looked at (`importance_signals`): Going, Hearts, comments, how many places post it, how many people did
more than see it, and `quiet`, seen by QUIET_SEEN people or more with under QUIET_SHARE of them tapping. A card whose
signals changed since then goes to the same two Sonnet helpers as a new one (sources/models/importance-move.md), with its
level and its signals. Then:

- a card moves only when both helpers move it the same way, and one step a day at most, up or down;
- a re-rate never moves a card to 1: level 1 (routine business, only its followers see it) is the first rating's call, so
  views alone never take a card out of other people's Feeds (BP app feed-learns 15; Jesse, 2026-12-02);
- a weekly Event stays at 3 at most (importance.held).

The signals come from `public.importance_signals`, which leaves the admin's own taps out. A card either helper left out waits
for tomorrow with its old signals, so it is asked again. `prepare` and `keep` are steps of importance.py's own.

  python3 sources/scripts/importance_moves.py --selftest
"""

import json
import shutil
import sys
from datetime import datetime, timedelta
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parent))
import importance  # noqa: E402
import write_judged  # noqa: E402
from db import DbError  # noqa: E402,F401  (the self-test's)
from two_checks import agree, record_rest, told  # noqa: E402

DAYS = 14
QUIET_SEEN, QUIET_SHARE = 50, 0.02  # seen by 50 or more, under 2% tapped: the helpers may lower it (BP app feed-learns 15)
SIGNALS = ("going", "hearts", "comments", "places", "tapped", "quiet")
READINGS = ("importance-move.jsonl", "importance-move-2.jsonl")
FOLDER = "importance-moves"
ASK = 25  # ids to a signals call: 100 took up to 10.5 s a call at 50,000 people, past the 8 s limit (BP app feed-learns 21)


def signals_of(row):
    """A card's signals as the re-rate compares them, from importance_signals' row."""
    # Its own host's posting is no news: a card posted by none or one place counts as one.
    return {"going": row["going"], "hearts": row["hearts"], "comments": row["comments"], "places": max(row["places"], 1),
            "tapped": row["tapped"], "quiet": quiet(row["seen"], row["tapped"]), "seen": row["seen"]}


def quiet(seen, tapped):
    """Many saw it and almost none acted: a share, so a few made-up views can't make a card quiet."""
    return seen >= QUIET_SEEN and tapped < seen * QUIET_SHARE


def summed(rows):
    """One line's signals over its dates: counts added, places and people at the most of any date."""
    out = {k: sum(r[k] for r in rows) for k in ("going", "hearts", "comments")}
    out.update({k: max(r[k] for r in rows) for k in ("places", "tapped", "seen")})
    out["quiet"] = quiet(out["seen"], out["tapped"])
    return out


BASE = {"going": 0, "hearts": 0, "comments": 0, "places": 1, "tapped": 0, "quiet": False}  # a card nobody has touched


def changed(now, then):
    """True when a signal moved since the card was last looked at; never looked at counts as untouched (BASE)."""
    then = {**BASE, **(then or {})}
    return any(now.get(k, BASE[k]) != then[k] for k in SIGNALS)


def why(now, then):
    """The move's reason in words, from what changed."""
    then, parts = {**BASE, **(then or {})}, []
    for k, word in (("places", "posted by {} places"), ("going", "{} Going"), ("hearts", "{} Hearts"), ("comments", "{} comments"),
                    ("tapped", "opened by {}")):
        if now.get(k, BASE[k]) != then[k]:
            parts.append(word.format(now.get(k, BASE[k])))
    if now.get("quiet") and not then.get("quiet"):
        parts.append(f"seen by {now['seen']}, opened by {now.get('tapped', 0)}")
    return ", ".join(parts) or "no change"


def signals(db, ids):
    out = {}
    for at in range(0, len(ids), ASK):
        for r in db.rest("POST", "rpc/importance_signals", {"p_ids": ids[at:at + ASK]}) or []:
            out[r["id"]] = signals_of(r)
    return out


def cards(db, today, now):
    """(lines, stored): every card of the next DAYS days with a level, laid out as the helpers read it, Events with their
    other dates; each line's level and the signals it had when last looked at, by line id."""
    end = today + timedelta(days=DAYS)
    rows = importance.pages(db, "club_events?select=id,title,location,description,category,sport,source_name,club_id,submitted_by,"
                                "place_entry_id,importance,importance_signals,clubs(name,status,private)&status=eq.approved&kind=eq.event"
                                f"&importance=not.is.null&friends_only=is.false&event_date=lte.{end}"
                                f"&and={quote(f'(or(event_date.gte.{today},end_at.gte.{today}))')}&order=event_date,id")
    rows = [r for r in rows if r.get("importance") and not (r.get("clubs") or {}).get("private")]
    by_id = {r["id"]: r for r in rows}
    weeks = importance.weekly_series(db, today) if rows else set()
    lines = importance.lay(rows, weeks)
    for e in lines:
        e["kind"], e["level"] = "event", by_id[e["id"]]["importance"]
        e["same"] = [i for i in e["same"] if by_id[i]["importance"] == e["level"]]  # a date rated apart moves on its own
    left = {r["id"] for r in rows} - {i for e in lines for i in (e["id"], *e["same"])}
    for i in sorted(left):  # each its own line, so every dated card can move
        r = by_id[i]
        lines += [{**e, "kind": "event", "id": i, "same": [], "level": r["importance"]} for e in importance.lay([r], weeks)]
    since = quote((now - timedelta(days=30)).isoformat())
    news = importance.pages(db, "board_items?select=id,title,blurb,category,source_name,published_at,created_at,posted_at,starts_at,"
                                f"ends_on,team_ids,importance,importance_signals&status=eq.published&importance=not.is.null"
                                f"&category=in.({','.join(sorted(write_judged.NEWS_CATEGORIES))})&published_at=gte.{since}&order=id")
    for n in news:
        if n.get("importance") and write_judged.news_times(n)[1] > now:
            lines.append({"kind": "news", "id": n["id"], "title": n["title"], "host": n.get("source_name") or "",
                          "about": " ".join((n.get("blurb") or "").split())[:300], "category": n["category"], "same": [],
                          "level": n["importance"]})
            by_id[n["id"]] = n
    return lines, {e["id"]: by_id[e["id"]].get("importance_signals") for e in lines}


def message(lines):
    keep = ("id", "title", "host", "place", "about", "category", "game", "weekly", "city", "level", "signals")
    return "".join(json.dumps({k: e[k] for k in keep if k in e} | ({"news": True} if e["kind"] == "news" else {}),
                              ensure_ascii=False) + "\n" for e in lines)


def prepare(run_, now=None):
    folder = run_.folder / FOLDER
    for name in READINGS:
        (run_.folder / name).unlink(missing_ok=True)
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    try:
        lines, stored = cards(run_.db, run_.today, now or datetime.now(write_judged.LOCAL))
        now_sig = signals(run_.db, sorted({i for e in lines for i in (e["id"], *e["same"])}))
    except Exception as e:  # no column or function yet, or anything else: the morning goes on, and says so
        (folder / "skipped.txt").write_text(why_ := f"[importance] moves skipped: {' '.join(str(e).split())[:150]}")
        return print(why_)
    ask = []
    for e in lines:
        got = [now_sig[i] for i in (e["id"], *e["same"]) if i in now_sig]
        if got and changed(sig := summed(got), stored.get(e["id"])):
            ask.append({**e, "signals": {k: v for k, v in sig.items() if v and not (k == "places" and v == 1)},
                        "was": stored.get(e["id"]), "now": sig})
    (folder / "lines.json").write_text(json.dumps(ask, indent=1, ensure_ascii=False))
    for i in range(0, len(ask), importance.BATCH):
        (folder / f"batch-{i // importance.BATCH + 1}.txt").write_text(message(ask[i:i + importance.BATCH]))
    print(f"[importance] moves: {len(ask)} of {len(lines)} cards changed signals, "
          f"{len(list(folder.glob('batch-*.txt')))} batches ({folder})")


def decide(lines, first, second, record=None):
    """{line id: new level} for the lines both helpers answered: one step their way when both move it the same way (each
    helper's level as a way, up, down or stay, settled by Two-checks' `same`), never to 1 unless it is there already, a
    weekly one at 3 at most. `record` gets each settle's split row."""
    out = {}
    for e in lines:
        if e["id"] not in first or e["id"] not in second:
            continue
        old = e["level"]
        way = agree(f"Up, down or stay from {old}?", e["id"],
                    told(*((a > old) - (a < old) for a in (first[e["id"]], second[e["id"]]))), settle="same",
                    agent="importance moves", record=record)
        new = old + 1 if way == 1 else max(old - 1, 2) if way == -1 else old
        if e["kind"] == "event":
            new = importance.held(new, {"weekly": e.get("weekly")})
        out[e["id"]] = new
    return out


def save(db, lines, by_id):
    """Each answered line's new level, on the dates still at its old one, and its signals now, so tomorrow asks only about what
    changes again."""
    for e in lines:
        if e["id"] not in by_id:
            continue
        table = "club_events" if e["kind"] == "event" else "board_items"
        ids = ",".join((e["id"], *e["same"]))
        body = {"importance_signals": {k: e["now"][k] for k in SIGNALS}}
        if by_id[e["id"]] != e["level"]:
            body["importance"] = by_id[e["id"]]
        db.rest("PATCH", f"{table}?id=in.({ids})&importance=eq.{e['level']}", body, prefer="return=minimal")


def keep(run_, dry_run=False):
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[morning] importance moves failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run_, dry_run):
    folder = run_.folder / FOLDER
    if (folder / "skipped.txt").exists():
        return [(folder / "skipped.txt").read_text()]
    f = folder / "lines.json"
    lines = json.loads(f.read_text()) if f.exists() else []
    if not lines:
        return []
    done = run_.part(f"{FOLDER}/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    first, second = [importance.answers_in(p.read_text() if p.exists() else "") for p in (run_.folder / n for n in READINGS)]
    splits = []
    by_id = decide(lines, first, second, splits.append)
    if not dry_run:
        save(run_.db, lines, by_id)
        record_rest(run_.db, splits)
    moved = [e for e in lines if by_id.get(e["id"], e["level"]) != e["level"]]
    up = sum(by_id[e["id"]] > e["level"] for e in moved)
    both, same = importance.agreement(lines, first, second)
    out = [f"[importance] moves: {len(lines)} asked, {up} up, {len(moved) - up} down, {len(by_id) - len(moved)} stay, "
           f"{len(lines) - len(by_id)} wait for tomorrow; the helpers agreed on {same} of {both}"
           + (" (dry run: nothing written)" if dry_run else "")]
    out += [f"- {e['title']}: {e['level']} → {by_id[e['id']]} ({why(e['now'], e['was'])})" for e in moved]
    done.save(out)
    return out


def selftest():
    from morning_run import FakeDb, Run
    from datetime import date
    import tempfile
    checks = []
    ok = lambda good, what: checks.append((bool(good), what))

    line = lambda i, level, **more: {"id": i, "kind": "event", "level": level, "same": [], **more}
    lines = [line("up", 3), line("jump", 2), line("down", 4), line("city", 2, city=True), line("meet", 1, city=True),
             line("weekly", 3, weekly=True), line("one", 3), line("news", 2, kind="news"), line("two", 2), line("rise", 1)]
    first = {"up": 4, "jump": 5, "down": 1, "city": 1, "meet": 1, "weekly": 5, "one": 5, "news": 1, "two": 1, "rise": 3}
    second = {"up": 5, "jump": 5, "down": 2, "city": 1, "meet": 1, "weekly": 5, "news": 1, "two": 1, "rise": 2}
    rows = []
    got = decide(lines, first, second, rows.append)
    ok([(r["agent"], r["item"], r["answers"], r["verdict"]) for r in rows if r["item"] in ("up", "jump", "rise")]
       == [("importance moves", "up", [1, 1], 1), ("importance moves", "jump", [1, 1], 1), ("importance moves", "rise", [1, 1], 1)]
       and not any(r["split"] for r in rows), f"the way each helper moves it, settled by Two-checks' same: {rows}")
    rows = []
    ok(decide([line("a", 3)], {"a": 4}, {"a": 3}, rows.append) == {"a": 3} and [r["split"] for r in rows] == [True],
       "one up, one stay: it stays, a split kept")
    ok(got == {"up": 4, "jump": 3, "down": 3, "city": 2, "meet": 1, "weekly": 3, "news": 2, "two": 2, "rise": 2},
       f"one step a day, never to 1 (a 1 stays and may rise), a weekly at 3 at most, one helper alone waits: {got}")
    ok(decide([line("a", 3)], {"a": 4}, {"a": 3}) == {"a": 3}, "a move into 4 needs both helpers")
    ok(decide([line("a", 3)], {"a": 2}, {"a": 3}) == {"a": 3} and decide([line("a", 3)], {"a": 2}, {"a": 2}) == {"a": 2},
       "a move down needs both helpers too")

    ok(not changed({"going": 0, "hearts": 0, "comments": 0, "places": 1, "tapped": 0, "quiet": False}, None)
       and changed({"places": 2}, {"places": 1}) and changed({"quiet": True}, None) and changed({"places": 1}, {"places": 2}),
       "only a signal that moved sends a card again; never looked at is untouched, its own host's posting included")
    ok(signals_of({"going": 0, "hearts": 0, "comments": 0, "places": 0, "tapped": 0, "seen": 0})["places"] == 1,
       "a card no place posts counts as its own host's one")
    ok(summed([{"going": 1, "hearts": 0, "comments": 0, "places": 2, "tapped": 3, "seen": 30},
               {"going": 2, "hearts": 1, "comments": 0, "places": 3, "tapped": 0, "seen": 10}])
       == {"going": 3, "hearts": 1, "comments": 0, "places": 3, "tapped": 3, "seen": 30, "quiet": False},
       "a line's dates add their Going and Hearts, its places and people are its busiest date's")
    ok(quiet(50, 0) and quiet(100, 1) and not quiet(49, 0) and not quiet(100, 2) and not quiet(50, 1)
       and not signals_of({"going": 0, "hearts": 0, "comments": 0, "places": 1, "tapped": 0, "seen": 21})["quiet"],
       "quiet: seen by 50 or more, under 2% opened; 20 made-up views make no card quiet")
    ok(why({"places": 3, "going": 2, "quiet": False}, {"places": 1}) == "posted by 3 places, 2 Going"
       and why({"quiet": True, "seen": 60}, {}) == "seen by 60, opened by 0", "the reason says what changed")

    ev = lambda i, title, day, level, sig=None, **more: {
        "id": i, "title": title, "event_date": day, "source_name": "Sal's", "club_id": None, "submitted_by": None, "clubs": None,
        "description": "Win meat", "importance": level, "importance_signals": sig, **more}
    sig = lambda **k: {"id": k.pop("id"), "going": 0, "hearts": 0, "comments": 0, "places": 1, "seen": 0, "tapped": 0, **k}
    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={
            "club_events?select=id,title,location": [ev("m1", "Market", "2026-12-01", 3, {"places": 1}),
                                                     ev("m2", "Market", "2026-12-08", 3, {"places": 1}),
                                                     ev("s", "Story time", "2026-12-02", 2, {"places": 1}),
                                                     ev("t", "Market", "2026-12-15", 4)],
            "club_events?select=title,club_id": [], "board_items?": [],
            "rpc/importance_signals": lambda m, p, b: [sig(id=i, places=3 if i == "m2" else 1, tapped=2 if i == "t" else 0)
                                                       for i in b["p_ids"]]})
        r = Run(Path(tmp), date(2026, 11, 29), db)
        prepare(r, datetime(2026, 11, 29, 8, tzinfo=write_judged.LOCAL))
        laid = json.loads((r.folder / FOLDER / "lines.json").read_text())
        read = next(c[1] for c in db.calls if c[1].startswith("club_events?select=id,title,location"))
        ok([(e["id"], e["same"], e["signals"]) for e in laid] == [("m1", ["m2"], {"places": 3}), ("t", [], {"tapped": 2})],
           f"only lines whose signals moved are asked, a date rated apart its own line: {laid}")
        ok("importance=not.is.null" in read and "event_date=lte.2026-12-13" in read, "the next 14 days, with a level")
        batch = (r.folder / FOLDER / "batch-1.txt").read_text()
        ok('"level": 3' in batch and '"signals": {"places": 3}' in batch and '"was"' not in batch and '"same"' not in batch,
           f"the helpers see the level and the signals now: {batch}")
        (r.folder / READINGS[0]).write_text('{"id": "m1", "importance": 5}\n{"id": "t", "importance": 4}\n')
        (r.folder / READINGS[1]).write_text('{"id": "m1", "importance": 4}\n')
        lines_ = keep(r)
        w = [(c[1], c[2]) for c in db.writes("club_events")]
        ok(w == [("club_events?id=in.(m1,m2)&importance=eq.3", {"importance_signals": {"going": 0, "hearts": 0, "comments": 0,
                                                                                         "places": 3, "tapped": 0, "quiet": False},
                                                              "importance": 4})],
           f"a move writes its dates still at the old level, with the signals now; one helper alone writes nothing: {w}")
        ok(lines_[0].startswith("[importance] moves: 2 asked, 1 up, 0 down, 0 stay, 1 wait") and lines_[1] == "- Market: 3 → 4 (posted by 3 places)"
           and keep(r) == lines_ and len(db.writes("club_events")) == 1, f"the report names each move and why; run again, nothing: {lines_}")

    with tempfile.TemporaryDirectory() as tmp:
        class Down:
            def rest(self, *a, **k):
                raise DbError("POST", "rpc/importance_signals", 404, "no function")
        r = Run(Path(tmp), date(2026, 11, 29), Down())
        prepare(r)
        ok(keep(r)[0].startswith("[importance] moves skipped"), "no function yet: the morning goes on, and says so")

    failed = [what for good, what in checks if not good]
    for what in failed:
        print(f"FAIL {what}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        sys.exit(0 if selftest() else 1)
    print(__doc__)
