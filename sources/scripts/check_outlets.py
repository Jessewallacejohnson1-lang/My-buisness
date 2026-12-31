#!/usr/bin/env python3
"""
check_outlets.py: does a news outlet's story reach the Town feed, or stay out, as Jesse's rules say? (BP app
docs/plans/area-news, ticket 02; the bar is the ticket's: 9 of 10 against a hand call.)

The fixture is a saved copy of the outlets' feeds (2026-12-22: 171 stories from 13 feeds, a week of each and WJON's
older St. Joseph stories), each story with a hand call that two readers made apart, from the map's rules, and agreed
on: `st-joseph` and `area-in` are in the Town feed, `area-out`, `never` and `far` are out. It holds the stories' words,
so it stays in the private BP app repo, not here; the check runs on the Mac.

One reading goes the way a morning does, without the cheap model's flags (every story counts as flagged):
  1. the judge (sources/models/judge.md, A news outlet's stories) calls each story;
  2. the writer keeps or skips each item by its town (write_judged.skip_reason, outlet_place);
  3. two helpers rate each Area news (sources/models/news-importance.md); the lower level counts, 4 or 5 shows.
A story is in when it is about the Town, or Area news at level 4 or 5; a story the judge wrote no item for is out. It
prints every story it got wrong and exits 1 below the bar.

Run it after any change to judge.md's outlet rules, news-importance.md's Area news, the town file's `area_towns` or the
routine's model. It reads through Claude Code on Jesse's plan (no API key, no bill): about 9 messages a reading.

  python3 sources/scripts/check_outlets.py [--model sonnet] [--runs 1] [--judge FILE] [--fixture FILE]
  python3 sources/scripts/check_outlets.py --selftest
"""

import argparse, json, sys
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_flags import ask, flags_in
from towns import TOWNS, DEFAULT
import importance
import write_judged

SOURCES = Path(__file__).resolve().parents[1]
JUDGE = SOURCES / "models" / "judge.md"
LEVELS = SOURCES / "models" / "news-importance.md"
FIXTURE = Path.home() / "BP app/docs/plans/area-news/assets/02-judge-check/fixture.json"
BAR = 0.9
CHUNK = 25  # stories in one message
IN = {"st-joseph", "area-in"}
NOTE = "This page is a news outlet's feed: each story below is one piece of News, wherever it happened."  # morning.OUTLET_NOTE
THIS_CHECK = """

## This run is a check

The files named above aren't here. The message below holds each page's line from `pages.json` and then its text: a
news outlet's stories, each with its headline, the day it was published, its link and the start of its words. Every
story counts as flagged. Judge each story as of the day it was published, so an old story is not "in the past". Skip the
title skill and give every item `interest` null. Answer with the judged items only, one JSON object per line and
nothing else. Give each item `page`, the page's id, and as `source_url` the story's link exactly as the page writes it.
"""


def link_key(url):
    return write_judged.link_key(write_judged.clean_link(url or ""))


def messages(fixture):
    """The judge's messages: the outlets' stories, CHUNK at a time, a page's own together."""
    stories = [(p, block) for p in fixture["pages"] for block in p["text"].split("\n\n") if block.strip()]
    day = date.fromisoformat(fixture["day"])
    out = []
    for i in range(0, len(stories), CHUNK):
        part, pages = stories[i:i + CHUNK], []
        for p, block in part:
            if not pages or pages[-1][0] is not p:
                pages.append((p, []))
            pages[-1][1].append(block)
        text = "\n".join(f"=== PAGE {p['file']} ===\npages.json: " + json.dumps(
            {"file": p["file"], "name": p["name"], "url": p["url"], "category": p["category"], "trust": p["trust"],
             "outlet": True}) + f"\n{NOTE}\n\n" + "\n\n".join(blocks) + "\n" for p, blocks in pages)
        out.append(f"Today is {day:%A, %B %-d, %Y}. The town is {TOWNS[DEFAULT]['display']}, Minnesota.\n\n{text}")
    return out


def placed(items, town=TOWNS[DEFAULT]):
    """{a story's link: "home", its Area news line, or why the writer skips it}, for the judge's items, as the writer
    decides them. An item that isn't an outlet's (the judge named another poster) goes by the writer's rule for that."""
    out = {}
    for it in items:
        if not isinstance(it.get("source_url"), str):
            continue
        it = {**it, "trust": "secondhand"}  # the check doesn't score it, and the writer wants one it knows
        why = write_judged.skip_reason(it, town)
        spot = write_judged.outlet_place(it, town) if not why and write_judged.outlet(it.get("source_name")) else None
        key = link_key(it["source_url"])
        if why:
            out.setdefault(key, f"skipped: {why}")
        elif it.get("politics") is True:
            out[key] = "local politics: on Community only"
        elif spot and spot != write_judged.HOME_NEWS and it.get("kind") == "news":
            out[key] = {"id": key, "title": it.get("title") or "", "host": it["source_name"], "town": spot,
                        "about": " ".join((it.get("blurb") or "").split())[:300], "category": it.get("category") or "announcement"}
        else:
            out[key] = "home"
    return out


def score(calls, where, levels):
    """Each story right or wrong: in when the writer keeps it as the Town's own, or as Area news both helpers rate
    importance.AREA_LEAST or more (`levels`: {link: the lower level}); else out."""
    rows = []
    for c in calls:
        key = link_key(c["link"])
        got = where.get(key)
        if isinstance(got, dict):
            level = levels.get(key)
            shows, said = (level or 0) >= importance.AREA_LEAST, f"Area news ({got['town']}), level {level or 'none'}"
        else:
            shows, said = got == "home", got or "dropped by the judge"
        rows.append({**c, "shows": shows, "said": said, "right": shows == (c["call"] in IN)})
    return rows


def read_all(model, system, msgs, parse):
    def one(text):
        for attempt in (1, 2):
            answer, usage = ask(model, system, text)
            got = parse(answer)
            if got:
                return got, usage
        raise RuntimeError(f"no lines in the answer, twice: {answer[-300:]}")
    with ThreadPoolExecutor(max_workers=3) as pool:
        return list(pool.map(one, msgs))


def tokens(answers):
    return sum(u.get(k, 0) for _, u in answers for k in ("input_tokens", "cache_creation_input_tokens",
                                                          "cache_read_input_tokens", "output_tokens"))


def reading(model, fixture, judge):
    """One reading: (each story's row, the tokens it took, the judge's items)."""
    answers = read_all(model, Path(judge).read_text() + THIS_CHECK, messages(fixture), flags_in)
    items = [x for got, _ in answers for x in got]
    where = placed(items)
    area = [v for v in where.values() if isinstance(v, dict)]
    levels, used = {}, tokens(answers)
    if area:
        batches = [importance.message(area[i:i + importance.BATCH]) for i in range(0, len(area), importance.BATCH)]
        two = [read_all(model, LEVELS.read_text(), batches, importance.news_answers_in) for _ in range(2)]
        first, second = ({k: v for got, _ in r for k, v in got.items()} for r in two)
        levels = {i: v[0] for i, v in importance.decide_news(area, first, second).items()}
        used += tokens(two[0]) + tokens(two[1])
    return score(fixture["calls"], where, levels), used, items


def selftest():
    calls = [{"link": "https://wjon.com/levy/", "call": "st-joseph"}, {"link": "https://wjon.com/costco/", "call": "area-in"},
             {"link": "https://wjon.com/cafe/", "call": "area-out"}, {"link": "https://wjon.com/court/", "call": "never"},
             {"link": "https://wjon.com/far/", "call": "far"}, {"link": "https://wjon.com/storm/", "call": "area-in"}]
    item = lambda link, town, area="area", **kw: {"kind": "news", "title": "A story", "source_name": "WJON", "town": town,
                                                    "area": area, "source_url": f"https://wjon.com/{link}/?utm_source=rss", **kw}
    where = placed([item("levy", "St. Joseph", "town"), item("costco", "St. Cloud"), item("cafe", "Foley"),
                    item("far", "Rochester"), item("storm", "Central Minnesota", trust="official")])
    cut = lambda url: link_key(url)
    rows = score(calls, where, {cut("https://wjon.com/costco/"): 4, cut("https://wjon.com/cafe/"): 3})
    fixture = {"day": "2026-12-22", "pages": [{"file": "wjon--1", "name": "WJON", "url": "https://wjon.com/feed/", "category": "radio",
                                               "trust": "squishy", "text": "\n\n".join(f"Story {i}\nhttps://wjon.com/{i}/" for i in range(30))}]}
    msgs = messages(fixture)
    checks = [
        ([r["shows"] for r in rows] == [True, True, False, False, False, False],
         f"in: the Town's own and Area news at level 4; out: under the bar, dropped, past the miles, not yet rated: {rows}"),
        ([r["right"] for r in rows] == [True] * 5 + [False] and "level none" in rows[5]["said"] and "Rochester" in rows[4]["said"]
         and rows[3]["said"] == "dropped by the judge", f"each story is right or wrong against its hand call, and says why: {rows}"),
        (len(msgs) == 2 and msgs[0].count("\n\nStory ") == CHUNK and '"outlet": true' in msgs[1] and "Tuesday, December 22, 2026" in msgs[0],
         "the stories go out a chunk at a time, each page marked as an outlet's"),
    ]
    failed = [why for ok, why in checks if not ok]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--model", default="sonnet", help="the judge's and the helpers' model (default sonnet, the routine's)")
    ap.add_argument("--runs", type=int, default=1, help="readings, scored together (default 1)")
    ap.add_argument("--judge", default=JUDGE, help="another copy of judge.md, to try a change")
    ap.add_argument("--fixture", default=FIXTURE, help="the private fixture (default: the BP app repo's)")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    fixture = json.loads(Path(args.fixture).read_text())
    run = SOURCES.parent / ".runs" / "check-outlets" / datetime.now().strftime("%Y%m%d-%H%M%S")
    run.mkdir(parents=True, exist_ok=True)
    print(f"[outlets] {len(fixture['calls'])} stories, {sum(c['call'] in IN for c in fixture['calls'])} of them in by hand, "
          f"{args.runs} readings", flush=True)
    right = total = 0
    for n in range(1, args.runs + 1):
        rows, used, items = reading(args.model, fixture, args.judge)
        (run / f"items-{n}.jsonl").write_text("".join(json.dumps(x, ensure_ascii=False) + "\n" for x in items))
        (run / f"rows-{n}.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False))
        ok = sum(r["right"] for r in rows)
        ins = [r for r in rows if r["call"] in IN]
        print(f"[outlets] run {n}, {args.model}: {ok} of {len(rows)} right; in by hand and shown {sum(r['shows'] for r in ins)} of "
              f"{len(ins)}, out by hand and shown {sum(r['shows'] for r in rows if r['call'] not in IN)} of {len(rows) - len(ins)}; "
              f"{used:,} tokens", flush=True)
        for r in rows:
            if not r["right"]:
                print(f"  wrong: {r['title'][:70]} ({r['outlet']}): by hand {r['call']}, the run says {r['said']}")
        right, total = right + ok, total + len(rows)
    print(f"[outlets] {'PASS' if right / total >= BAR else 'FAIL'}: {right} of {total} right ({right / total:.1%}); bar {BAR:.0%}. Kept in {run}")
    sys.exit(0 if right / total >= BAR else 1)


if __name__ == "__main__":
    main()
