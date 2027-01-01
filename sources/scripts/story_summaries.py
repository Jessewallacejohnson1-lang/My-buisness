#!/usr/bin/env python3
"""
story_summaries.py: what a Newsroom's website story says, in 2 to 4 sentences of our own, for its News page (BP app
docs/plans/news, ticket 07; Jesse, 2026-12-31: a News card grows into its page, "not taking them to the link").

`prepare` lays out each story of the last LOOKBACK days with no summary yet, its page read politely, in batches of BATCH.
One helper writes them (story-summary.md). `check` turns away a summary with a number its page doesn't have or a run of
the page's own words, and lays the rest out for a second helper with its own brief (story-summary-check.md). `keep`, a
step of `morning.py finish`, saves the ones it agreed to. A story left without one still opens its page, on its card's
short line, and is tried again the next morning while it is in the look back.

  python3 sources/scripts/story_summaries.py prepare [--days 60]
  python3 sources/scripts/story_summaries.py check
  python3 sources/scripts/story_summaries.py keep --dry-run
  python3 sources/scripts/story_summaries.py --selftest
"""

import argparse
import json
import re
import shutil
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote, urlparse

sys.path.insert(0, str(Path(__file__).resolve().parent))
import registry  # noqa: E402
import write_judged  # noqa: E402
from card_tags import lines_in  # noqa: E402
from db import DbError  # noqa: E402
from run import fetch, late, to_text  # noqa: E402

LOOKBACK = 8     # days, as the photo step's: a morning that failed is made up the next
BATCH = 8        # stories to a helper
PAGE_MOST = 8000  # characters of a page: the longest of 24 stories read 8,966, its foot being other stories' links
SHORTEST, LONGEST = 40, 600
OFF = ()         # outlets that asked us to stop, by source_name: none of theirs is written. Clear theirs in the database too
COPIED = 10      # this many words in a row as the page has them is the page's sentence, not ours,
PLAIN = 6        # when this many of them are no name or number: "May 28 against the Bismarck Larks at Joe Faber Field" isn't
SOCIAL = re.compile(r"//([\w-]+\.)*(facebook|instagram|youtube)\.com/", re.I)
SAID = {w: i for i, w in enumerate("one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen "
                                   "sixteen seventeen eighteen nineteen".split(), 1)} \
    | {w: 10 * i for i, w in enumerate("twenty thirty forty fifty sixty seventy eighty ninety".split(), 2)}


def due(db, days=LOOKBACK, now=None):
    """(the stories with no summary, how many have one) among a Newsroom's website stories of the last `days`: showing in
    the Town feed or on Community, or Area news waiting for its level. A link to a site's home page is no story."""
    since = ((now or datetime.now(timezone.utc)) - timedelta(days=days)).isoformat()
    rows = db.rest("GET", "board_items?select=id,title,blurb,source_name,source_url,summary&newsroom=is.true&source_url=like.http*"
                          "&or=(status.in.(published,community),and(status.eq.staging,town.not.is.null))"
                          f"&created_at=gte.{quote(since)}&order=created_at.desc&limit=300")
    stories = [r for r in rows if not SOCIAL.search(r["source_url"]) and urlparse(r["source_url"]).path.strip("/")
               and r["source_name"] not in OFF]
    return [r for r in stories if not r.get("summary")], sum(bool(r.get("summary")) for r in stories)


def prepare(run, get=fetch, days=LOOKBACK, now=None):
    folder = run.folder / "story-summaries"
    if folder.exists():
        shutil.rmtree(folder)
    for name in ("story-summaries.jsonl", "story-summary-checks.jsonl"):  # an earlier prepare's answers
        (run.folder / name).unlink(missing_ok=True)
    folder.mkdir(parents=True)
    try:
        rows, have = due(run.db, days, now)
    except DbError as e:  # the morning goes on without them
        (folder / "skipped.txt").write_text(why := f"[summaries] skipped: {' '.join(str(e).split())[:150]}")
        return print(why)
    stories, shut = [], []
    for r in rows:
        if late(run.stop):
            shut.append(f"{r['source_name']}: {r['title']} (out of time)")
            continue
        try:
            page = to_text(get(r["source_url"])[1])[:PAGE_MOST]
        except Exception as e:  # St. Cloud Times answers 402: its card's short line stands
            shut.append(f"{r['source_name']}: {r['title']} ({' '.join(str(e).split())[:60]})")
            continue
        stories.append({"id": r["id"], "outlet": r["source_name"], "headline": r["title"], "line": r.get("blurb") or "", "page": page})
    (folder / "stories.json").write_text(json.dumps({"have": have, "stories": stories, "shut": shut}, indent=1, ensure_ascii=False))
    lay(folder, "batch", stories)
    print(f"[summaries] {len(stories)} stories to write in {len(list(folder.glob('batch-*.txt')))} batches ({folder}); "
          f"{have} have one, {len(shut)} pages wouldn't open")


def lay(folder, name, rows):
    for i in range(0, len(rows), BATCH):
        (folder / f"{name}-{i // BATCH + 1}.txt").write_text(
            "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows[i:i + BATCH]))


def words(text):
    return re.findall(r"[a-z0-9]+", str(text).lower().replace("’", "").replace("'", ""))


def figure(digits):
    return digits.lstrip("0") or "0"


def numbers(tokens):
    """Every number a text gives, in figures: "1st" is 1, "sixteen" 16, "twenty-nine" 29."""
    has = {figure(n) for w in tokens for n in re.findall(r"\d+", w)} | {str(SAID[w]) for w in tokens if w in SAID}
    return has | {str(SAID[a] + SAID[b]) for a, b in zip(tokens, tokens[1:]) if SAID.get(a, 0) >= 20 and 0 < SAID.get(b, 0) < 10}


def wrong(summary, story):
    """Why a summary can't go to the second helper, or None: its length, a number its story doesn't have, or the page's
    own sentence."""
    if not SHORTEST <= len(summary) <= LONGEST:
        return f"{len(summary)} characters"
    known = words(" ".join((story["page"], story["headline"], story["line"])))
    has, said, page = numbers(known), words(summary), " " + " ".join(known) + " "
    for says, step in ((" next year", 1), (" last year", -1)):  # the brief has the summary name the year itself
        has |= {str(int(n) + step) for n in has if re.fullmatch(r"20\d\d", n)} if says in page else set()
    if new := [n for w in said for n in re.findall(r"\d+", w) if figure(n) not in has]:
        return f"{', '.join(new)} isn't on its page"
    plain = [w[0].islower() for w in re.findall(r"[A-Za-z0-9]+", summary.replace("’", "").replace("'", ""))]
    for i in range(len(said) - COPIED + 1):
        if sum(plain[i:i + COPIED]) >= PLAIN and f" {' '.join(said[i:i + COPIED])} " in page:
            return f"the page's own words: {' '.join(said[i:i + COPIED])}"
    return None


def written(run):
    """(what `prepare` laid out, {id: summary} that pass `wrong`, [why the others don't]), or None with nothing laid out."""
    path = run.folder / "story-summaries" / "stories.json"
    if not path.exists():
        return None
    laid = json.loads(path.read_text())
    by_id, good, bad = {s["id"]: s for s in laid["stories"]}, {}, []
    for ln in lines_in(run.folder / "story-summaries.jsonl"):
        story = by_id.get(ln.get("id")) if isinstance(ln, dict) else None
        text = " ".join(str(ln.get("summary") or "").split()) if story else ""
        if not text:
            continue
        if why := wrong(text, story):
            bad.append(f"{story['outlet']}: {story['headline']} ({why})")
        else:
            good[story["id"]] = text
    return laid, good, bad


def check(run):
    got = written(run)
    if not got or not got[1]:
        return print("[summaries] nothing to check")
    laid, good, bad = got
    folder = run.folder / "story-summaries"
    for old in folder.glob("check-*.txt"):
        old.unlink()
    lay(folder, "check", [{**s, "summary": good[s["id"]]} for s in laid["stories"] if s["id"] in good])
    print("\n".join([f"[summaries] {len(good)} to check in {len(list(folder.glob('check-*.txt')))} batches ({folder})",
                     *(f"- Turned away: {b}" for b in bad)]))


def keep(run, dry_run=False):
    """Saves the summaries the second helper agreed to; its report lines. Anything that breaks is one line."""
    try:
        return kept_lines(run, dry_run)
    except Exception as e:
        return [f"[summaries] failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run, dry_run):
    got, skipped = written(run), run.folder / "story-summaries" / "skipped.txt"
    if not got:
        return [skipped.read_text()] if skipped.exists() else []
    done = run.part(f"story-summaries/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    laid, good, bad = got
    said = {ln["id"]: ln for ln in lines_in(run.folder / "story-summary-checks.jsonl")
            if isinstance(ln, dict) and isinstance(ln.get("ok"), bool) and isinstance(ln.get("id"), str) and ln["id"] in good}
    yes = [i for i, ln in said.items() if ln["ok"]]
    saved = 0
    for i in yes if not dry_run else ():
        saved += len(run.db.rest("PATCH", f"board_items?id=eq.{i}&summary=is.null", {"summary": good[i]},
                                 prefer="return=representation") or [])
    of, name = laid["have"] + len(laid["stories"]) + len(laid["shut"]), {s["id"]: f"{s['outlet']}: {s['headline']}" for s in laid["stories"]}
    lines = [f"[summaries] {laid['have'] + (len(yes) if dry_run else saved)} of {of} website stories have a summary, "
             f"{len(yes) if dry_run else saved} new" + (" (dry run: nothing written)" if dry_run else "")]
    lines += [f"- No summary, its page wouldn't open: {s}" for s in laid["shut"]]
    lines += [f"- No summary: {b}" for b in bad]
    lines += [f"- No summary, the second helper said no: {name[i]} ({' '.join(str(ln.get('why') or 'no reason').split())[:120]})"
              for i, ln in said.items() if not ln["ok"]]
    if unread := len(good) - len(said):
        lines.append(f"- {unread} written but not checked: tomorrow")
    done.save(lines)
    return lines


def selftest():
    global OFF
    import tempfile
    from datetime import date
    from morning_run import FakeDb, Run
    checks = []
    ok = lambda good, why: checks.append((bool(good), why))

    page = ("Christmas Tree Pickup\nThe City of St. Cloud will pick up trees on Friday, January 1st and Friday, January 8th. "
            "Residents may place one tree beside their garbage cart by 6:00 a.m. on their pickup day at no charge.")
    story = {"id": "a", "outlet": "KNSI", "headline": "Tree pickup Jan 1 and Jan 8", "line": "One free.", "page": page}
    ours = "St. Cloud collects Christmas trees on January 1 and January 8. Put yours by the cart by 6 AM. The first one is free."
    ok(wrong(ours, story) is None, f"our own words, the page's numbers in any spelling, pass: {wrong(ours, story)}")
    ok(wrong(ours.replace("January 8", "January 9"), story) == "9 isn't on its page", "a number the page doesn't have is turned away")
    hats = {**story, "page": "Dec 30, 2026. The shop knitted 780 hats and plans to do it all again next year."}
    ok(wrong("The shop knitted 780 hats and plans another drive in 2027.", hats) is None
       and wrong("The shop knitted 780 hats and plans another drive in 2028.", hats) == "2028 isn't on its page",
       "\"next year\" on the page is the year after the page's own")
    ok(wrong("Residents may place one tree beside their garbage cart by 6:00 a.m. on their pickup day at no charge.", story)
       .startswith("the page's own words: "), "the page's own sentence is turned away")
    ok(numbers(words("Sixteen shows, twenty-nine percent, the 07th, forty and three")) == {"16", "20", "9", "29", "7", "40", "3"},
       "a number the page spells out is there in figures")
    ok(wrong("The St. Cloud Rox open May 28 against the Bismarck Larks at Joe Faber Field.",
             {**story, "page": "The Rox open May 28 against the Bismarck Larks at Joe Faber Field in 2027."}) is None,
       "names and a date in a row are nobody's sentence")
    ok(wrong("Trees.", story) == "6 characters" and wrong("a" * 601, story) == "601 characters", "too short and too long are turned away")

    row = lambda i, url="https://knsiradio.com/2026/12/23/tree/", **more: {"id": i, "title": story["headline"], "blurb": "One free.",
                                                                          "source_name": "KNSI", "source_url": url, "summary": None, **more}
    rows = [row("a"), row("b"), row("c"), row("no"), row("had", summary="Said."), row("shut", "https://www.sctimes.com/story/1"),
            row("home", "https://www.stearnscountymn.gov/"), row("post", "https://www.facebook.com/x/posts/1")]

    def get(url):
        if "sctimes" in url:
            raise OSError("HTTP Error 402: Payment Required")
        return 200, f"<html><body><p>{page}</p></body></html>"

    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={"board_items": lambda method, path, body: rows if method == "GET" else [{"id": "x"}]})
        run = Run(Path(tmp), date(2026, 12, 31), db)
        (run.folder / "story-summaries.jsonl").write_text("yesterday's")
        prepare(run, get)
        asked = [json.loads(x) for x in (run.folder / "story-summaries" / "batch-1.txt").read_text().splitlines()]
        ok([x["id"] for x in asked] == ["a", "b", "c", "no"] and "January 8th" in asked[0]["page"]
           and not (run.folder / "story-summaries.jsonl").exists(),
           f"each website story with none, its page's words with it; never a post, a home page or one that has it: {asked}")
        OFF = ("KNSI",)
        ok(due(db) == ([], 0), "an outlet that asked us to stop has none written")
        OFF = ()
        line = lambda i, text: json.dumps({"id": i, "summary": text}) + "\n"
        (run.folder / "story-summaries.jsonl").write_text(
            line("a", ours) + "not json\n" + line("b", ours.replace("8", "9")) + line("c", ours) + line("no", ours) + line("zz", ours))
        check(run)
        second = [json.loads(x) for x in (run.folder / "story-summaries" / "check-1.txt").read_text().splitlines()]
        ok([(x["id"], x["summary"]) for x in second] == [("a", ours), ("c", ours), ("no", ours)],
           f"the second helper sees each summary that passes beside its page: {second}")
        (run.folder / "story-summary-checks.jsonl").write_text(
            '{"id": "a", "ok": true}\n{"id": "no", "ok": false, "why": "names the wrong city"}\n{"id": "b", "ok": true}\n')
        dry = keep(run, True)
        ok(not db.writes("board_items") and dry[0] == "[summaries] 2 of 6 website stories have a summary, 1 new (dry run: nothing written)",
           f"a dry run writes nothing: {dry}")
        lines = keep(run)
        sent = db.writes("board_items")
        ok([(m, p, b) for m, p, b in sent] == [("PATCH", "board_items?id=eq.a&summary=is.null", {"summary": ours})],
           f"only a summary the second helper agreed to is saved, never over one there: {sent}")
        ok(lines == ["[summaries] 2 of 6 website stories have a summary, 1 new",
                     "- No summary, its page wouldn't open: KNSI: Tree pickup Jan 1 and Jan 8 (HTTP Error 402: Payment Required)",
                     "- No summary: KNSI: Tree pickup Jan 1 and Jan 8 (9 isn't on its page)",
                     "- No summary, the second helper said no: KNSI: Tree pickup Jan 1 and Jan 8 (names the wrong city)",
                     "- 1 written but not checked: tomorrow"], f"the report says how many have one and why the rest don't: {lines}")
        ok(keep(run) == lines and len(db.writes("board_items")) == 1, "a finish run again neither writes nor reports twice")

        def refuse(*_):
            raise DbError("GET", "board_items", 500, "down")
        down = Run(Path(tmp), date(2026, 12, 31), FakeDb(answers={"board_items": refuse}))
        prepare(down, get)
        ok(keep(down) == ["[summaries] skipped: Supabase GET board_items failed 500: down"], "with no database the morning goes on and says so")
    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "check", "keep"])
    ap.add_argument("--days", type=int, default=LOOKBACK)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from morning_run import Run
    from run import Supabase
    folder, today = registry.find_root() / ".runs" / "morning", datetime.now(write_judged.LOCAL).date()
    if a.step == "check":
        check(Run(folder, today))
    elif a.step == "prepare":
        prepare(Run(folder, today, Supabase()), days=a.days)
    elif a.step == "keep":
        print("\n".join(keep(Run(folder, today, Supabase()), a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
