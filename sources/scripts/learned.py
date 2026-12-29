#!/usr/bin/env python3
"""
learned.py: the morning report's Learned block (BP app learning-loops 03). Each Learning loop's line from the ledger
(private.learned, private.learned_runs; learning-loops 02): Misses in, fixed by itself, waiting for Jesse's yes,
Repeats, then each new page a loop made for a host, what waits for his yes, what was undone, and the loops' share of the
week's Claude use.

  python3 sources/scripts/learned.py --selftest

morning.py finish adds report_lines(db, today) to the report row; BP app's sheet.py review prints block() read live.
"""

import argparse, sys
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo

LOCAL = ZoneInfo("America/Chicago")
CAP = 25  # all loops together, % of the week's Claude limit (learning-loops map, Q4)
LOOPS = {"town_data": "Town data", "agents": "Agents", "app_health": "App health", "feedback": "Neighbour feedback",
         "search": "Search"}  # the nightly job's order (learning-loops 04)


def at(stamp):
    return datetime.fromisoformat(str(stamp).replace("Z", "+00:00"))


def block(got, since, now=None):
    """The block's lines from public.learned_since's answer; none while no loop exists."""
    misses = got.get("learned") or []
    loops = set(got.get("loops") or []) | {m["loop"] for m in misses}
    if not loops:
        return []
    since, lines = at(since), ["Learned"]
    # Misses in and fixed: each run's own counts (ledger.py run-end misses= fixed=). Waiting: every row waiting or stopped
    # now, however old (learned_since answers them all). A loop with no run since the last report did not run.
    runs = [r for r in got.get("runs") or [] if at(r["started_at"]) > since]
    for loop in sorted(loops, key=lambda x: (list(LOOPS).index(x) if x in LOOPS else len(LOOPS), x)):
        mine = [r for r in runs if r["loop"] == loop]
        if not mine:
            lines.append(f"- {LOOPS.get(loop, loop)}: did not run")
            continue
        total = lambda col: sum(r.get(col) or 0 for r in mine)
        rows = [m for m in misses if m["loop"] == loop]
        waiting = sum(m["status"] in ("waiting", "stopped") for m in rows)
        repeats = sum(bool(m.get("repeated_at")) and at(m["repeated_at"]) > since for m in rows if m["status"] != "undone")
        lines.append(f"- {LOOPS.get(loop, loop)}: {total('misses')} in, {total('fixed')} fixed, {waiting} waiting, "
                     f"{repeats} {'Repeat' if repeats == 1 else 'Repeats'}")
    # A host's page (BP app watch-every-place 73): its key is `profile|page|<host>`, its note the parts it went live without.
    lines += [f"- New page: {m['key'].split('|', 2)[2]}" + (f" ({m['note']})" if m.get("note") else "") for m in misses
              if m["status"] == "fixed" and str(m.get("fix") or "").startswith("page ") and at(m["updated_at"]) > since]
    # `note`: why it waits, what was tried, why it was undone (learning-loops 02).
    what = lambda m: f"{LOOPS.get(m['loop'], m['loop'])}: {m.get('quote') or m['key']}"
    lines += [f"- Waiting for your yes: {what(m)} (came back twice, so the loop stopped" + (f": {m['note']})" if m.get("note") else ")")
              for m in misses if m["status"] == "stopped"]
    lines += [f"- Waiting for your yes: {what(m)}" + (f" ({m['note']})" if m.get("note") else "") for m in misses
              if m["status"] == "waiting"]
    why = lambda m: m.get("note") or (f"fix {m['fix']}" if m.get("fix") else "its fix") + " made it worse"
    lines += [f"- Undone: {what(m)} ({why(m)})" for m in misses if m["status"] == "undone"]
    # The week's Claude limit resets Friday 5 AM Central (learning-loops 04); each run keeps the week's use before and after.
    here = (now or datetime.now(timezone.utc)).astimezone(LOCAL)
    reset = (here - timedelta(days=(here.weekday() - 4) % 7)).replace(hour=5, minute=0, second=0, microsecond=0)
    reset -= timedelta(days=7) * (reset > here)
    used = [r["use_after"] - r["use_before"] for r in got.get("runs") or []
            if at(r["started_at"]) >= reset and r.get("use_before") is not None and r.get("use_after") is not None]
    if used:
        lines.append(f"- Loops used {sum(max(u, 0) for u in used)}% of the week ({CAP}% cap)")
    return lines


def report_lines(db, today, now=None):
    """The block for the report row (morning.py finish): the ledger since the last report's row, through public.learned_since,
    as the `watch` role can't read schema private over REST."""
    last = db.rest("GET", f"morning_reports?select=saved_at&day=lt.{today}&order=day.desc&limit=1") or []
    since = last[0]["saved_at"] if last else datetime.combine(today, datetime.min.time(), LOCAL).isoformat()
    got = db.rest("POST", "rpc/learned_since", {"p_since": since})
    return block(got if isinstance(got, dict) else {}, since, now)


def selftest():
    passed, failed = 0, []

    def check(ok, what):
        nonlocal passed
        print(("ok    " if ok else "FAIL  ") + what)
        if ok:
            passed += 1
        else:
            failed.append(what)
    since = "2026-12-11T12:05:00+00:00"
    check(block({"learned": [], "runs": [], "loops": []}, since) == [] and block({}, since) == [], "no loop yet: no block")
    now = datetime.fromisoformat("2026-12-12T13:00:00+00:00")  # Saturday 7 AM in St. Joseph
    run = lambda loop, at="2026-12-12T08:00:00+00:00", before=None, after=None, misses=None, fixed=None: {
        "loop": loop, "started_at": at, "ended_at": at, "use_before": before, "use_after": after, "misses": misses,
        "fixed": fixed}
    miss = lambda status, loop="town_data", key="sjbp.org|not_event", quote="Bingo is not an event", repeats=0, repeated_at=None, note=None: {
        "loop": loop, "kind": "takeout", "key": key, "quote": quote, "status": status, "fix": "a1b2c3d", "repeats": repeats,
        "repeated_at": repeated_at, "note": note, "seen_at": "2026-12-12T08:01:00+00:00", "updated_at": "2026-12-12T08:20:00+00:00"}
    night = {"learned": [miss("fixed")] * 3 + [miss("waiting", key="kpower|hours", quote="Holiday hours posted as an Event")],
             "runs": [run("town_data", misses=4, fixed=3)], "loops": ["town_data"]}
    check(block(night, since, now)[:2] == ["Learned", "- Town data: 4 in, 3 fixed, 1 waiting, 0 Repeats"],
          f"a loop's line counts its Misses in, fixed and waiting ({block(night, since, now)[:2]})")
    many = {"learned": [miss("fixed", key="firecrawl|410"), miss("new", key="bound|time")],
            "runs": [run("town_data", "2026-12-11T13:00:00+00:00", misses=1, fixed=0),  # a run by hand after the report
                     run("town_data", misses=23, fixed=1), run("town_data", "2026-12-11T08:00:00+00:00", misses=5, fixed=5)],
            "loops": ["town_data"]}
    check(block(many, since, now)[1] == "- Town data: 24 in, 1 fixed, 0 waiting, 0 Repeats",
          f"Misses in and fixed are the runs' own counts since the last report (23 failing pages on one key are 23 in), "
          f"a run before it left out ({block(many, since, now)[1]})")
    undone_only = {"learned": [miss("undone", loop="agents", key="hook|stop", note="the next run failed")],
                   "runs": [run("agents", "2026-12-10T08:00:00+00:00"), run("town_data", misses=0, fixed=0)],
                   "loops": ["agents", "town_data"]}
    check(block(undone_only, since, now)[1:3] == ["- Town data: 0 in, 0 fixed, 0 waiting, 0 Repeats", "- Agents: did not run"],
          f"a loop with no run since the last report did not run, even when the undo step changed one of its rows "
          f"({block(undone_only, since, now)[1:3]})")
    page = lambda host, status="fixed", **kw: {**miss(status, key=f"profile|page|{host}", quote=f"{host}: 1 coming, no page"),
                                               "fix": "page red-dirt-road", **kw}
    pages = {"learned": [page("Red Dirt Road", note="no photo yet"), page("Dented K Quarter Horse Ranch"),
                         page("The Old Band", updated_at="2026-12-10T08:20:00+00:00"), miss("fixed"),
                         page("The BLT Band", "waiting", fix=None, note="is_the_host: its page is a fan page")],
             "runs": [run("town_data", misses=5, fixed=3)], "loops": ["town_data"]}
    check(block(pages, since, now)[2:] == [
        "- New page: Red Dirt Road (no photo yet)", "- New page: Dented K Quarter Horse Ranch",
        "- Waiting for your yes: Town data: The BLT Band: 1 coming, no page (is_the_host: its page is a fan page)"],
        f"a page made since the last report by its host's name, with what it lacks; a host the two agents split on waits "
        f"for a yes ({block(pages, since, now)[2:]})")
    old = "2026-11-30T08:20:00+00:00"
    still = {"learned": [{**miss("stopped", key="firecrawl|410", quote="Firecrawl: HTTP Error 410: Gone", note="last tried: x"),
                          "updated_at": old},
                         {**miss("waiting", key="kpower|hours", quote="Holiday hours"), "updated_at": old}],
             "runs": [run("town_data", misses=0, fixed=0)], "loops": ["town_data"]}
    check(block(still, since, now)[1:] == [
        "- Town data: 0 in, 0 fixed, 2 waiting, 0 Repeats",
        "- Waiting for your yes: Town data: Firecrawl: HTTP Error 410: Gone (came back twice, so the loop stopped: last tried: x)",
        "- Waiting for your yes: Town data: Holiday hours"],
        f"a row waiting or stopped since before the last report still waits, and is still listed ({block(still, since, now)[1:]})")
    quiet = {**night, "runs": [run("agents", "2026-12-10T08:00:00+00:00"), run("town_data", misses=4, fixed=3)],
             "loops": ["agents", "town_data"]}
    check(block(quiet, since, now)[1:3] == ["- Town data: 4 in, 3 fixed, 1 waiting, 0 Repeats", "- Agents: did not run"],
          f"a loop with no run since the last report: did not run; loops in the nightly job's order ({block(quiet, since, now)[1:3]})")
    check(block({"learned": [], "runs": [run("town_data")], "loops": ["town_data"]}, since, now)[1]
          == "- Town data: 0 in, 0 fixed, 0 waiting, 0 Repeats", "a loop that ran and found nothing says 0, not did not run")
    last_night = "2026-12-12T08:05:00+00:00"
    worse = {**night, "runs": [run("town_data", misses=4, fixed=2)], "learned": [
        miss("fixed", key="bound|time", quote="Hockey at 7 PM, not 6 PM", repeats=1, repeated_at=last_night),
        miss("fixed", key="bound|place", quote="Hockey at the wrong rink", repeats=1, repeated_at="2026-12-05T08:05:00+00:00"),
        miss("stopped", key="firecrawl|410", quote="Firecrawl: HTTP Error 410: Gone", repeats=2, repeated_at=last_night,
             note="tried a new reader twice"),
        miss("waiting", key="kpower|hours", quote="", note="the fix deletes neighbours' rows"),
        miss("undone", key="sjbp.org|reader", quote="Bingo read as 3 Events", note="the next read found 0 Events"),
        miss("undone", key="sjbp.org|title", quote="Bingo Night!!")]}
    check(block(worse, since, now)[1:] == [
        "- Town data: 4 in, 2 fixed, 2 waiting, 2 Repeats",
        "- Waiting for your yes: Town data: Firecrawl: HTTP Error 410: Gone (came back twice, so the loop stopped: tried a new reader twice)",
        "- Waiting for your yes: Town data: kpower|hours (the fix deletes neighbours' rows)",
        "- Undone: Town data: Bingo read as 3 Events (the next read found 0 Events)",
        "- Undone: Town data: Bingo Night!! (fix a1b2c3d made it worse)"],
        f"a Repeat since the last report counted, an older one not; each yes and each undo on its own line, with why "
        f"({block(worse, since, now)[1:]})")
    week = {**night, "runs": [run("town_data", "2026-12-10T08:00:00+00:00", 30, 35),  # Thursday: last week, the reset is Friday 5 AM
                              run("town_data", "2026-12-12T08:00:00+00:00", 40, 42), run("agents", "2026-12-12T08:40:00+00:00", 42, 43),
                              run("app_health", "2026-12-12T09:10:00+00:00", 43, None)], "loops": ["town_data", "agents"]}
    check(block(week, since, now)[-1] == "- Loops used 3% of the week (25% cap)",
          f"the week's use: each run's since Friday 5 AM, a run with no number after left out ({block(week, since, now)[-1]})")
    check(block(week, "2026-12-10T12:00:00+00:00", datetime.fromisoformat("2026-12-11T09:00:00+00:00"))[-1]
          == "- Loops used 8% of the week (25% cap)", "Friday before 5 AM is still last week")
    check(not any("of the week" in x for x in block(night, since, now)), "no run with its use read: no use line")
    from morning_run import FakeDb
    db = FakeDb(answers={"morning_reports": [{"saved_at": since}], "rpc/learned_since": night})
    lines = report_lines(db, date(2026, 12, 12), now)
    check(lines == block(night, since, now) and ("POST", "rpc/learned_since", {"p_since": since}) in db.calls
          and not db.writes(), f"the report row: the ledger since the last report's row, read only ({db.calls})")
    db = FakeDb()
    check(report_lines(db, date(2026, 12, 12), now) == []
          and db.calls[-1][2] == {"p_since": "2026-12-12T00:00:00-06:00"}, "no report before: since the start of today; no answer, no block")
    print(f"{passed} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--selftest", action="store_true")
    if ap.parse_args().selftest:
        return selftest()
    ap.error("--selftest")


if __name__ == "__main__":
    main()
