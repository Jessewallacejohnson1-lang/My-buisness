#!/usr/bin/env python3
"""
live_news.py: at each social read, two helpers go over every News the app shows, and what both call over or told twice comes
out (Jesse, 2026-12-28, BP app news 06). A News was judged once, as it went up; the 17 taken out by hand in December had
been up a median of 40 hours, most of them "today" on a later day, or one story from two hosts.

  python3 sources/scripts/live_news.py prepare          every live News, and the Events that share words with one, in
                                                        .runs/morning/live-news/batch.txt (sources/models/live-news.md)
  python3 sources/scripts/live_news.py keep [--dry-run]  both helpers' lines (a.jsonl, b.jsonl there): what they agree on is
                                                        taken out by public.feed_judge, which keeps why and leaves a News a
                                                        neighbour hearted
  python3 sources/scripts/live_news.py --selftest

Two-checks settles each News with the `same` rule. Never taken out: one posted today as over (its "today" is still today;
told twice, it goes the same day), one put back after a take-out, or the copy another is taken out for. More than MOST at
once is a helper gone wrong: none goes, each is named. The morning report names each take-out with the feed judge's (feed_judge.report_lines).
"""
import argparse, json, shutil, sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parent))
from registry import find_root
from read_events import LOCAL
from run import Supabase
from db import DbError
import write_judged
from feed_judge import LIVE, in_list
from two_checks import agree, record_rest

NEWS = "id,title,blurb,category,source_name,newsroom,post_words,posted_at,ends_on,starts_at,created_at,published_at,importance,team_ids"
WORDS = 220   # of a post's own words shown on a News's line
AHEAD = 45    # days of Events a News may be told as
MOST = 12     # taken out at one read


def live(db, now):
    """Every News the feed can show now, oldest first."""
    since = quote((now - timedelta(days=write_judged.NEWS_MOST + 1)).isoformat())
    # ponytail: 1,000 rows at most, about 130 in Dec 2026; past a few hundred, lay them out in overlapping batches.
    rows = db.rest("GET", f"board_items?select={NEWS}&status=in.(published,community)&published_at=gte.{since}&order=published_at&limit=1000") or []
    return [n for n in rows if write_judged.local(n["published_at"]) <= now < write_judged.news_times(n)[1]]


def near(news, events):
    """The Events that share two title words with a live News: the ones it may tell again."""
    said = [write_judged.stems(n["title"], n["source_name"]) for n in news]
    return [e for e in events if any(len(write_judged.stems(e["title"], e["source_name"]) & s) >= write_judged.OTHERS_SHARE for s in said)]


def day_of(n):
    return write_judged.local(n.get("posted_at") or n["published_at"]).date()


def line(key, n):
    leaves = write_judged.news_times(n)[1] - timedelta(minutes=1)
    words = " ".join((n.get("post_words") or "").split())
    return (f"{key} | {n['source_name']}{' (news outlet)' if n.get('newsroom') else ''} | posted {day_of(n):%a %b} {day_of(n).day} | shows to {leaves:%b} {leaves.day} | "
            f"{n['title']}. {n.get('blurb') or ''}".rstrip() + (f' | its post: "{words[:WORDS]}"' if words else ""))


def layout(news, events, now):
    """(the helpers' file, {number: its row's id, title, host and day})."""
    at = now.astimezone(LOCAL)
    keys = {f"n{i:03d}": n for i, n in enumerate(news, 1)} | {f"e{i:03d}": e for i, e in enumerate(events, 1)}
    out = [f"Now: {at:%A, %B} {at.day}, {at.year}, {at:%-I:%M %p}, in Chicago. {len(news)} News.\n"]
    out += [line(k, n) for k, n in keys.items() if k[0] == "n"]
    if events:
        out += ["\nEvents"] + [f"{k} | {e['source_name']} | {e['event_date']} {e.get('start_time') or ''} | {e['title']}" for k, e in keys.items() if k[0] == "e"]
    return "\n".join(out) + "\n", {k: {"id": r["id"], "title": r["title"], "host": r["source_name"],
                                      **({"day": day_of(r).isoformat(), "outlet": bool(r.get("newsroom")),
                                          "size": len(f"{r.get('blurb') or ''}{r.get('post_words') or ''}")} if k[0] == "n" else {})} for k, r in keys.items()}


def prepare(out, now=None, db=None):
    now, db = now or datetime.now(timezone.utc), db or Supabase()
    folder = out / "live-news"
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    news, today = live(db, now), now.astimezone(LOCAL).date()
    if not news:
        return print("[live news] nothing to go over")
    events = db.rest("GET", f"club_events?select=id,title,source_name,event_date,start_time&{LIVE}&sport=is.null"
                            f"&event_date=gte.{today}&event_date=lte.{today + timedelta(AHEAD)}&order=event_date&limit=1000") or []
    text, laid = layout(news, near(news, events), now)
    back = db.rest("GET", f"feed_judgments?select=news_id&outcome=eq.taken%20out&news_id=in.{in_list(n['id'] for n in news)}") or []
    back = {r["news_id"] for r in back}  # taken out once and live again: someone put it back
    (folder / "batch.txt").write_text(text)
    (folder / "laid.json").write_text(json.dumps({"today": today.isoformat(), "rows": laid, "back": sorted(back)}, indent=1))
    print(f"[live news] {len(news)} News to go over ({folder / 'batch.txt'})")


def answers(path, laid):
    """{number: ("over",) or ("twice", the one to keep)} one helper gave, or None when it didn't read the whole list."""
    got, read = {}, None
    for ln in path.read_text().splitlines() if path.exists() else []:
        try:
            a = json.loads(ln.strip().strip(",")) if ln.strip().startswith("{") else {}
        except ValueError:
            continue
        if "read" in a:
            read = a["read"]
        elif a.get("news") in laid and str(a["news"]).startswith("n"):
            keep = a.get("keep")
            if a.get("out") == "over":
                got[a["news"]] = ("over", None, a.get("why"))
            elif a.get("out") == "twice" and keep in laid and keep != a["news"]:
                got[a["news"]] = ("twice", keep, a.get("why"))
    return got if read == sum(k.startswith("n") for k in laid) else None


def one_way(laid, a, b):
    """Where the two helpers name one pair the other way round, both are read as one: an outlet's copy goes, else the one
    with fewer words. They agree it is told twice, and which copy stays is no reason to leave both up."""
    a, b = dict(a), dict(b)
    for x, (what, y, why) in list(a.items()):
        if what == "twice" and b.get(y, ())[:2] == ("twice", x) and x not in b and y not in a:
            goes, stays = sorted((x, y), key=lambda k: (not laid[k]["outlet"], laid[k]["size"], k))
            for got in (a, b):
                got.pop(x, None), got.pop(y, None)
                got[goes] = ("twice", stays, why)
    return a, b


def decide(laid, a, b, today, back=(), record=None):
    """[(number, reason, the one kept or None, why)] both helpers agree on."""
    (a, b), out = one_way(laid, a, b), {}
    for k in sorted(set(a) | set(b)):
        said = [got[k][:2] if k in got else "stays" for got in (a, b)]
        verdict = agree("Is this live News over, or told twice?", laid[k]["id"], [lambda q, i, s=s: s for s in said],
                        settle="same", agent="live news", record=record)
        if verdict and verdict != "stays" and (verdict[0] == "twice" or laid[k]["day"] < today) and laid[k]["id"] not in back:
            out[k] = (*verdict, a[k][2])
    kept = {keep for _, keep, _ in out.values() if keep}
    # the copy another goes out for stays, unless it is over itself
    return [(k, *v) for k, v in out.items() if v[0] == "over" or k not in kept]


def keep(out, dry_run=False, db=None):
    folder = out / "live-news"
    if not (folder / "laid.json").exists():
        return print("[live news] nothing was laid out")
    kept = json.loads((folder / "laid.json").read_text())
    laid = kept["rows"]
    a, b = (answers(folder / f"{x}.jsonl", laid) for x in "ab")
    if a is None or b is None:
        return print(f"[live news] a helper didn't read the whole list ({'first' if a is None else 'second'}): nothing taken out, the next read goes over it")
    db, splits, lines = db or (None if dry_run else Supabase()), [], []
    acts = decide(laid, a, b, kept["today"], set(kept["back"]), splits.append)
    held = len(acts) > MOST
    gone = 0
    for k, reason, keeps, why in acts:
        n, why = laid[k], " ".join(str(why or "").split())[:250]
        if reason == "twice":
            why = f"Same as {laid[keeps]['id'][:8]}, {laid[keeps]['title']} ({laid[keeps]['host']}). {why}".strip()
        said = "held, too many at once" if held else "taken out"
        if not held and not dry_run:
            row = {"news_id": n["id"], "title": n["title"], "read_as": "live news", "outcome": "taken out", "why": f"Live News, {reason}: {why}"}
            try:
                said = db.rest("POST", "rpc/feed_judge", {"p_row": row})
            except DbError as e:
                said = f"not saved ({' '.join(str(e).split())[:150]})"
        gone += said == "taken out"
        lines.append(f"[live news]   {said}: {n['title']} ({n['host']}): {reason}, {why}")
    print("\n".join([f"[live news] {sum(k.startswith('n') for k in laid)} News gone over, {gone} taken out"
                     + (" (dry run: nothing written)" if dry_run else "")] + lines))
    if not dry_run:
        record_rest(db, splits)
    return lines


def selftest():
    import contextlib, io, tempfile
    from morning_run import FakeDb
    failed = []

    def check(ok, what):
        print(("ok    " if ok else "FAIL  ") + what)
        if not ok:
            failed.append(what)
    now = datetime(2026, 12, 24, 22, tzinfo=timezone.utc)  # Thursday 4 PM in Chicago
    nw = lambda i, title, day, host="Kidstop", **kw: {"id": f"id{i}", "title": title, "blurb": None, "category": "school", "source_name": host,
                                                      "newsroom": False, "post_words": None, "posted_at": None, "ends_on": None, "starts_at": None,
                                                      "created_at": f"2026-12-{day}T12:00:00+00:00", "published_at": f"2026-12-{day}T12:00:00+00:00", **kw}
    rows = [nw(0, "Long gone", 10), nw(1, "Sartell schools closed: snow", 23), nw(2, "KIDSTOP closing early today", 24),
            nw(3, "Feeney is D-III Player of the Year", 23, "WJON", newsroom=True), nw(4, "Feeney named top D-III player", 22, "SJU"),
            nw(5, "Fat Cat Pizzeria opening", 23, "The House"), nw(6, "Put back once", 22), nw(7, "Goes up later", 28)]
    events = [{"id": "ev1", "title": "Fat Cat Pizzeria Grand Opening", "source_name": "Fat Cat", "event_date": "2027-01-02", "start_time": "11 AM"},
              {"id": "ev2", "title": "Trivia Night", "source_name": "Krewe", "event_date": "2026-12-29", "start_time": "7 PM"}]
    db = FakeDb(answers={"board_items": rows, "club_events": events, "feed_judgments?": [{"news_id": "id6"}],
                         "rpc/feed_judge": lambda m, p, b: b["p_row"]["outcome"]})
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        with contextlib.redirect_stdout(io.StringIO()):
            prepare(out, now, db)
        text = (out / "live-news" / "batch.txt").read_text()
        laid = json.loads((out / "live-news" / "laid.json").read_text())["rows"]
        key = {v["title"]: k for k, v in laid.items()}
        check(text.startswith("Now: Thursday, December 24, 2026, 4:00 PM, in Chicago. 6 News.") and "Long gone" not in text and "Goes up later" not in text
              and "WJON (news outlet) | posted Wed Dec 23" in text and "Fat Cat Pizzeria Grand Opening" in text and "Trivia" not in text,
              f"every live News, none gone from the feed or still to go up, and only an Event that shares words with one: {text}")
        k = lambda t: key[t]
        snow, early, wjon, sju, house, back = (k(t) for t in ("Sartell schools closed: snow", "KIDSTOP closing early today", "Feeney is D-III Player of the Year",
                                                              "Feeney named top D-III player", "Fat Cat Pizzeria opening", "Put back once"))
        over = lambda n: {"news": n, "out": "over", "why": "yesterday's"}
        twice = lambda n, keep: {"news": n, "out": "twice", "keep": keep, "why": "one story"}

        def run(a, b, read=(6, 6)):
            for name, rows_, r in (("a", a, read[0]), ("b", b, read[1])):
                (out / "live-news" / f"{name}.jsonl").write_text("\n".join(["prose"] + [json.dumps(x) for x in [*rows_, {"read": r}]]))
            db.calls.clear()
            said = io.StringIO()
            with contextlib.redirect_stdout(said):
                keep(out, db=db)
            return [b["p_row"]["title"] for m, p, b in db.calls if p == "rpc/feed_judge"], said.getvalue()
        got, said = run([over(snow), over(early), twice(wjon, sju), twice(house, "e001"), over(back)],
                        [over(snow), over(early), twice(wjon, sju), twice(house, "e001"), over(back)])
        check(got == ["Sartell schools closed: snow", "Feeney is D-III Player of the Year", "Fat Cat Pizzeria opening"] and "6 News gone over, 3 taken out" in said
              and "Same as id4, Feeney named top D-III player (SJU)" in said,
              f"both agree: out; one posted today or put back once stays: {got} {said}")
        check(run([twice(early, snow)], [twice(early, snow)])[0] == ["KIDSTOP closing early today"], "told twice on the day it was posted: it goes that day")
        check(run([over(snow)], [])[0] == [] and run([over(snow)], [twice(snow, sju)])[0] == [], "one helper alone, or two reasons: it stays")
        check(run([twice(wjon, sju)], [twice(sju, wjon)])[0] == ["Feeney is D-III Player of the Year"] == run([twice(sju, wjon)], [twice(wjon, sju)])[0],
              "one pair named both ways round: the outlet's goes, never both")
        got, said = run([over(snow)], [over(snow)], (6, 3))
        check(got == [] and "didn't read the whole list (second)" in said, "a helper that stopped early: nothing is done")
        global MOST
        most, MOST = MOST, 1
        got, said = run([over(snow), twice(wjon, sju)], [over(snow), twice(wjon, sju)])
        MOST = most
        check(got == [] and said.count("held, too many at once") == 2, "too many at once: none goes, each is named")
    print(f"{len(failed)} failed" if failed else "all passed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("step", nargs="?", choices=["prepare", "keep"])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.step:
        ap.error("prepare or keep")
    out = find_root() / ".runs" / "morning"
    prepare(out) if a.step == "prepare" else keep(out, a.dry_run)


if __name__ == "__main__":
    main()
