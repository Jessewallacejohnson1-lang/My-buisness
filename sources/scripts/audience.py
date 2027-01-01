#!/usr/bin/env python3
"""
audience.py: who each Event is made for, Older adults, Families, Kids, Teens or Adults, when two helpers agree (BP app
inside-cards 35; Jesse, 2026-11-17: "i want this for every event like some could be family event", "if it's not
certain, it can be more broad, like for everyone").

The word goes in club_events.ages, where a source's age goes (inside-cards 30), so it shows where the age shows: "Older
adults | $5" under the place on the Event page, "Tue · 1 PM · Older adults" on the Town card. A source's age wins: the word
goes only where there is none, and the morning's judge writes a later age over it.

The same two helpers say which Events are school visits (a parent info night, a registration night, a visit day; BP app
town-feed 109; Jesse, 2026-12-31). Both must say so: club_events.school_visit then keeps it to families and that school's
own people (private.events_shown_to), and it is no longer followers only, since a family still choosing follows no school
yet. A found Event only: nobody hides what a neighbour posted.

`prepare` lays out the upcoming Events no helper has judged (club_events.audience_at), games aside, in batches of
BATCH for two helpers each (sources/models/audience.md). `keep`, a step of `morning.py finish`, writes the word where
both helpers gave the same one and it isn't Everyone, and marks every Event both answered as judged, so it is judged
once. A disagreement or Everyone shows nothing.

  python3 sources/scripts/audience.py prepare
  python3 sources/scripts/audience.py keep --dry-run
  python3 sources/scripts/audience.py --selftest
"""

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parent))
import registry  # noqa: E402
import run  # noqa: E402
import write_judged  # noqa: E402
import writer_wins  # noqa: E402
from batch import json_lines  # noqa: E402
from db import DbError, every_row  # noqa: E402
from two_checks import agree, record_rest, told  # noqa: E402

BATCH = 40
WORDS = writer_wins.FIELDS["ages"]["words"]  # club_events_ages_shape takes these; Everyone shows nothing
READINGS = ("audience.jsonl", "audience-2.jsonl")  # the two helpers' answers, in the run's folder
READ = ("id", "title", "host", "place", "about", "category")  # what a helper reads of an Event (audience.md)


def todo(db, today):
    """Approved upcoming Events not judged yet, games and a private Group's aside: what the helpers read, then its age
    and whether a neighbour posted it, which `keep` reads."""
    rows = every_row(db, "club_events?select=id,title,location,description,category,sport,source_name,club_id,ages,"
                         "submitted_by,clubs(name,status,private)"
                         "&status=eq.approved&kind=eq.event&audience_at=is.null"
                         f"&and={quote(f'(or(event_date.gte.{today},end_at.gte.{today}))')}&order=event_date,id")
    return [{"id": r["id"], "title": r["title"], "host": (r.get("clubs") or {}).get("name") or r.get("source_name") or "",
             "place": r.get("location") or "", "about": " ".join((r.get("description") or "").split())[:300],
             "category": r.get("category"), "ages": r.get("ages"), "found": not r.get("submitted_by")} for r in rows
            if not write_judged.is_game(r) and write_judged.town_sees(r)]


def prepare(folder, db, today):
    for name in READINGS:  # an earlier morning's answers: other Events'
        (folder.parent / name).unlink(missing_ok=True)
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    folder.mkdir(parents=True, exist_ok=True)
    try:
        events = todo(db, today)
    except DbError as e:  # club_events.audience_at isn't applied yet: the morning goes on without this step
        print(f"[audience] skipped: {' '.join(str(e).split())[:150]}")
        return []
    (folder / "events.json").write_text(json.dumps(events, indent=1, ensure_ascii=False))
    for i in range(0, len(events), BATCH):
        (folder / f"batch-{i // BATCH + 1}.txt").write_text(
            "\n".join(json.dumps({k: e[k] for k in READ}, ensure_ascii=False) for e in events[i:i + BATCH]) + "\n")
    print(f"[audience] {len(events)} Events to judge in {len(list(folder.glob('batch-*.txt')))} batches ({folder})")
    return events


def answers_in(text):
    """A helper's JSON lines, by Event id: (its word, whether it is a school visit); a line that isn't one is skipped."""
    out = {}
    for a in json_lines(text):
        if isinstance(a.get("id"), str) and isinstance(a.get("for"), str):
            out[a["id"]] = (a["for"].strip(), a.get("school_visit") is True)
    return out


def plan(events, first, second, record=None):
    """{id: its facts} for each Event both helpers answered: `ages`, the word when they agree on one of WORDS (Two-checks'
    `same`; not Everyone, a disagreement or a word off the list), and `school_visit` when both say so of a found Event
    (`both`). An Event either left out waits for tomorrow. `record` gets each settle's split row, a school visit's only
    when one of the two said it."""
    out = {}
    for e in events:
        if e["id"] in first and e["id"] in second:
            (word, visit), (word_2, visit_2) = first[e["id"]], second[e["id"]]
            word = agree("Who is it made for?", e["id"], told(word, word_2), settle="same", agent="audience", record=record)
            facts = out[e["id"]] = {"ages": word} if word in WORDS else {}
            if e.get("found") and (visit or visit_2) and agree("Is it a school visit?", e["id"], told(visit, visit_2),
                                                               agent="school visit", record=record):
                facts["school_visit"] = True
    return out


def keep(run_, dry_run=False):
    """Writes the agreed words and school visits; one report line, plus one per Event with either. Anything that breaks is
    one line."""
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[morning] audience failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run_, dry_run):
    folder = run_.folder / "audience"
    if not (folder / "events.json").exists():
        return []
    done = run_.part(f"audience/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    events = json.loads((folder / "events.json").read_text())
    first, second = (answers_in(f.read_text() if f.exists() else "") for f in (run_.folder / n for n in READINGS))
    splits = []
    settled, now = plan(events, first, second, splits.append), datetime.now(timezone.utc).isoformat()
    by_id, put, words, visits = {e["id"]: e for e in events}, [], 0, 0
    for event_id, facts in settled.items():
        e = by_id[event_id]
        send = writer_wins.change({"ages": e.get("ages")}, "audience", facts) or {}
        words, visits = words + ("ages" in send), visits + ("school_visit" in send)
        if send:
            put.append(f"- {e['title']}: " + ", ".join(
                [*([send["ages"]] if "ages" in send else []), *(["school visit"] if "school_visit" in send else [])]))
        if not dry_run:  # ages=is.null: a source's age that came meanwhile wins, and the Event is judged again tomorrow
            run_.db.rest("PATCH", f"club_events?id=eq.{event_id}" + ("&ages=is.null" if "ages" in send else ""),
                         {"audience_at": now, **send}, prefer="return=minimal")
    if not dry_run:
        record_rest(run_.db, splits)
    lines = ([f"[morning] who it's for: {words} of {len(settled)} Events judged got a word, {visits} are school visits, "
              f"{len(events) - len(settled)} wait for tomorrow" + (" (dry run: nothing written)" if dry_run else "")] + put)
    done.save(lines)
    return lines


def selftest():
    from morning_run import FakeDb, Run
    import tempfile
    checks = []
    ok = lambda good, why: checks.append((bool(good), why))

    events = [{"id": i, "title": t} for i, t in (("a", "Enhanced Fitness"), ("b", "Mass"), ("c", "Kid's Night Out"),
                                                    ("d", "Benedictine Certificate"), ("e", "Late"))]
    said = lambda words, *visits: {i: (w, i in visits) for i, w in words.items()}
    first = said({"a": "Older adults", "b": "Everyone", "c": "Kids", "d": "Adults", "e": "Teens"})
    second = said({"a": "Older adults", "b": "Everyone", "c": "Kids", "d": "Everyone"})
    rows = []
    p = plan(events, first, second, rows.append)
    ok(p == {"a": {"ages": "Older adults"}, "b": {}, "c": {"ages": "Kids"}, "d": {}},
       f"agree, Everyone, disagree, one missing: {p}")
    ok([(r["agent"], r["item"], r["settle"], r["split"]) for r in rows]
       == [("audience", "a", "same", False), ("audience", "b", "same", False), ("audience", "c", "same", False),
           ("audience", "d", "same", True)], f"settled by Two-checks' same, each split kept: {rows}")
    ok(plan([{"id": "x"}], said({"x": "Grown-ups"}), said({"x": "Grown-ups"})) == {"x": {}}, "a word off the list shows nothing")
    ok(answers_in('{"id": "a", "for": "Kids"}\nnot json\n{"id": "b"},\n{"id": "c", "for": "Teens", "school_visit": true}\n'
                  '{"id": "d", "for": "Teens", "school_visit": "no"}')
       == {"a": ("Kids", False), "c": ("Teens", True), "d": ("Teens", False)},
       "a broken line is skipped, and a school visit is only a plain true")
    # School visits (town-feed 109): the live miss, Teens and Families apart, both saying it is one.
    nights = [{"id": i, "found": i != "n"} for i in ("both", "one", "n", "none")]
    rows = []
    p = plan(nights, said({i["id"]: "Teens" for i in nights}, "both", "one", "n"),
             said({i["id"]: "Families" for i in nights}, "both", "n"), rows.append)
    ok(p == {"both": {"school_visit": True}, "one": {}, "n": {}, "none": {}},
       f"a school visit when both say so with no word agreed, not when one does, never a neighbour's own Event: {p}")
    ok([(r["item"], r["settle"], r["verdict"]) for r in rows if r["agent"] == "school visit"]
       == [("both", "both", True), ("one", "both", False)], f"a split is kept only where one of them said it: {rows}")

    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={"club_events?select=": [
            {"id": "a", "title": "Enhanced Fitness", "description": "  A weekly\nclass ", "clubs": {"name": "Church"}},
            {"id": "s", "title": "Kindergarten Registration Night", "source_name": "Kennedy Community School",
             "ages": "Ages 4–5"},
            {"id": "g", "title": "Cathedral vs Sauk Rapids", "sport": "hockey", "category": "watch_sports"},
            {"id": "p", "title": "Book club", "club_id": "c1", "clubs": {"name": "Ours", "status": "approved", "private": True}}]})
        r = Run(Path(tmp), datetime(2026, 11, 17).date(), db)
        got = prepare(r.folder / "audience", db, r.today)
        ok([e["id"] for e in got] == ["a", "s"] and got[0]["about"] == "A weekly class" and got[0]["host"] == "Church",
           f"a game and a private Group's Event are left out, the About is one line: {got}")
        batch = [json.loads(x) for x in (r.folder / "audience" / "batch-1.txt").read_text().splitlines()]
        ok([tuple(e) for e in batch] == [READ, READ] and "&audience_at=is.null" in db.calls[0][1]
           and "ages=is.null" not in db.calls[0][1], f"one batch of what a helper reads, an Event with an age too: {batch}")
        for name in READINGS:
            (r.folder / name).write_text('{"id": "a", "for": "Older adults"}\n'
                                         '{"id": "s", "for": "Families", "school_visit": true}\n')
        lines = keep(r)
        w = db.writes("club_events")
        ok(len(w) == 2 and w[0][1] == "club_events?id=eq.a&ages=is.null" and w[0][2]["ages"] == "Older adults"
           and w[0][2]["audience_at"] and "school_visit" not in w[0][2],
           f"the agreed word is written where no age came meanwhile: {w}")
        ok(w[1][1] == "club_events?id=eq.s" and {k: v for k, v in w[1][2].items() if k != "audience_at"}
           == {"school_visit": True, "followers_only": False}, f"a school visit keeps its source's age, and is no longer followers only: {w}")
        ok([[x["item"] for x in c[2]["p_rows"]] for c in db.calls if c[1] == "rpc/record_two_check_splits"] == [["a", "s", "s"]],
           "the splits are sent with the words")
        ok(lines == ["[morning] who it's for: 1 of 2 Events judged got a word, 1 are school visits, 0 wait for tomorrow",
                     "- Enhanced Fitness: Older adults", "- Kindergarten Registration Night: school visit"]
           and keep(r) == lines and len(db.writes("club_events")) == 2, f"a finish run again neither writes nor reports twice: {lines}")

    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep"])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from morning_run import Run
    from read_events import LOCAL
    r = Run(registry.find_root() / ".runs" / "morning", datetime.now(LOCAL).date(), run.Supabase())
    if a.step == "prepare":
        prepare(r.folder / "audience", r.db, r.today)
    elif a.step == "keep":
        print("\n".join(keep(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
