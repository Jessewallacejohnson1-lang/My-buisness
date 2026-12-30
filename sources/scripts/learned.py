#!/usr/bin/env python3
"""
learned.py: the morning report's Learned block (BP app learning-loops 03). Each Learning loop's line from the ledger
(private.learned, private.learned_runs; learning-loops 02): Misses in, fixed by itself, waiting for Jesse's yes,
Repeats, then the Departments lines (each night's Promises: kept, broken, not checked; learning-loops 32), a Department
the Department loop opened (learning-loops 33), each new page a loop made for a host, what waits for his yes, what was undone, and the loops' share of the week's Claude use.

  python3 sources/scripts/learned.py --selftest

morning.py finish adds report_lines(db, today) to the report row; BP app's sheet.py review prints block() read live.
"""

import argparse, sys
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo

LOCAL = ZoneInfo("America/Chicago")
CAP = 25  # all loops together, % of the week's Claude limit (learning-loops map, Q4)
LOOPS = {"town_data": "Town data", "hunt": "Hunt", "departments": "Department loop", "agents": "Agents", "app_health": "App health",
         "feedback": "Neighbour feedback", "search": "Search"}  # the nightly job's order (learning-loops 04, 33)


def at(stamp):
    return datetime.fromisoformat(str(stamp).replace("Z", "+00:00"))


def departments(answers):
    """The Departments lines (BP app learning-loops 32) from learned_since's `promises`, every Promise's answer for the
    last night: how many are kept, broken and not checked, then each broken one (the most rows first) and each one not
    checked, by its Department and its sentence. `nights`: the nights in a row it has had that answer.
    A broken screen (the Screen walk's, BP app learning-loops 35) says where its still is, not a row count.
    Not checked is never counted kept. A Promise with no answer for the night is there too, not checked, with no
    `checked_at` (learned_since makes it up). When none of the Promise check's Promises has an answer, or none of the
    Screen walk's (`screen`), that script did not run: the line says so once, in place of a line for each of them."""
    ran = lambda screen: any(a.get("checked_at") for a in answers if bool(a.get("screen")) == screen)
    silent = [name for name, screen in (("the Promise check", False), ("the Screen walk", True)) if not ran(screen)]
    did_not_run = " and ".join(silent) + " did not run"
    if not answers:
        return [f"- Departments: {did_not_run}"]
    count = lambda answer: sum(a["answer"] == answer for a in answers)
    lines = [f"- Departments: {count('kept')} of {len(answers)} Promises kept, {count('broken')} broken, "
             f"{count('not checked')} not checked" + (f" ({did_not_run})" if silent else "")]
    for a in sorted(answers, key=lambda a: (a["answer"] != "broken", -(a.get("count") or 0), a["key"])):
        night = f", night {a['nights']}" if (a.get("nights") or 1) > 1 else ""
        if a["answer"] == "broken" and a.get("still"):
            lines.append(f"- Broken: {a['department']}: {a['sentence']} (the screen did not open{night}; still: {a['still']})")
        elif a["answer"] == "broken":
            lines.append(f"- Broken: {a['department']}: {a['sentence']} "
                         f"({a['count']} break{'s' if a['count'] == 1 else ''} it{night})")
        elif a["answer"] == "not checked" and ran(bool(a.get("screen"))):
            lines.append(f"- Not checked: {a['department']}: {a['sentence']} ({a.get('why') or 'no reason kept'}{night})")
    return lines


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
        if not mine and loop == "hunt":  # its own block, on Jesse's Mac, knows if it is turned on (BP app watch-every-place 82)
            continue
        if not mine:
            lines.append(f"- {LOOPS.get(loop, loop)}: did not run")
            continue
        total = lambda col: sum(r.get(col) or 0 for r in mine)
        rows = [m for m in misses if m["loop"] == loop]
        waiting = sum(m["status"] in ("waiting", "stopped") for m in rows)
        repeats = sum(bool(m.get("repeated_at")) and at(m["repeated_at"]) > since for m in rows if m["status"] != "undone")
        lines.append(f"- {LOOPS.get(loop, loop)}: {total('misses')} in, {total('fixed')} fixed, {waiting} waiting, "
                     f"{repeats} {'Repeat' if repeats == 1 else 'Repeats'}")
    if "promises" in got:  # a database from before the answers were kept has no such key, and no line
        lines += departments(got["promises"] or [])
    # A Department the Department loop opened (BP app learning-loops 33): its row's key is `opened|<department>`, its
    # quote the Department and how many Promises ("Business pages: 6 Promises").
    lines += [f"- Opened {m.get('quote') or m['key'].split('|', 1)[1]}" for m in misses
              if m["loop"] == "departments" and m["status"] == "fixed" and m["key"].startswith("opened|")
              and at(m["updated_at"]) > since]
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
    # The Departments lines (BP app learning-loops 32): each Promise's newest answer since the last report.
    answer = lambda name, said="kept", count=0, nights=1, why=None, department="Schools and teams", screen=False: {
        "key": f"{department.lower().replace(' ', '-')}|{name}", "night": "2026-12-11", "department": department,
        "sentence": f"{name} holds.", "answer": said, "count": count, "ids": [f"k {n}" for n in range(min(count or 0, 5))],
        "why": why, "still": None, "screen": screen, "nights": nights, "was": None, "checked_at": "2026-12-12T11:02:00+00:00"}
    # As learned_since makes up a Promise that has no answer for the last night: not checked, no checked_at.
    silent = lambda name, nights=1, **kw: {**answer(name, "not checked", None, nights, "no answer last night", **kw),
                                           "checked_at": None}
    walked = [answer(f"{n}-opens", screen=True) for n in ("town", "school", "map")]
    kept = [answer(n) for n in "abcdef"] + walked[:1]  # six the Promise check answers, one the Screen walk does
    check(not any("Departments" in x for x in block(night, since, now)),
          "a database that keeps no answers yet (learned_since without `promises`): no Departments line")
    check(block({**night, "promises": []}, since, now)[1:3] == ["- Town data: 4 in, 3 fixed, 1 waiting, 0 Repeats",
                                                              "- Departments: the Promise check and the Screen walk did not run"],
          f"no Promise has an answer: neither the Promise check nor the Screen walk ran, said after the loops' lines "
          f"({block({**night, 'promises': []}, since, now)[1:3]})")
    # A check that never ran is not checked, never kept and never left out (learning-loops 30): the Promises it
    # answers are counted not checked, and the line says which script did not run.
    departments_line = lambda answers: block({**night, "promises": answers}, since, now)[2:-1]
    no_check = [silent(n) for n in "abcdef"] + walked
    check(departments_line(no_check) == ["- Departments: 3 of 9 Promises kept, 0 broken, 6 not checked (the Promise check did not run)"],
          f"the Screen walk kept its screens and the Promise check never ran: its six Promises are counted not checked "
          f"and the line says it did not run, once ({departments_line(no_check)})")
    no_walk = kept[:6] + [silent(a["key"].split("|")[1], screen=True) for a in walked]
    check(departments_line(no_walk) == ["- Departments: 6 of 9 Promises kept, 0 broken, 3 not checked (the Screen walk did not run)"],
          f"the Promise check answered and the Screen walk's answers never came: its screens are counted not checked "
          f"({departments_line(no_walk)})")
    check(departments_line(walked) == ["- Departments: 3 of 3 Promises kept, 0 broken, 0 not checked (the Promise check did not run)"]
          and departments_line(kept[:6])[0].endswith("0 not checked (the Screen walk did not run)")
          and departments_line(no_check[:6] + no_walk[6:])[0].endswith("9 not checked (the Promise check and the Screen walk did not run)"),
          f"a first night with one script's answers only still says the other did not run ({departments_line(walked)})")
    gone = kept + [silent("old-rule", nights=2)]
    check(departments_line(gone) == ["- Departments: 7 of 8 Promises kept, 0 broken, 1 not checked",
                                     "- Not checked: Schools and teams: old-rule holds. (no answer last night, night 2)"],
          f"one Promise with no answer on a night its script ran (its file is gone) is counted and named not checked "
          f"({departments_line(gone)})")
    check(block({**night, "promises": kept}, since, now)[2:4] == [
        "- Departments: 7 of 7 Promises kept, 0 broken, 0 not checked", "- Waiting for your yes: Town data: Holiday hours posted as an Event"],
        f"every Promise kept: one line, before what waits ({block({**night, 'promises': kept}, since, now)[2:4]})")
    one_broken = kept + [answer("own-games", "broken", 50, nights=3)]
    check(block({**night, "promises": one_broken}, since, now)[2:4] == [
        "- Departments: 7 of 8 Promises kept, 1 broken, 0 not checked",
        "- Broken: Schools and teams: own-games holds. (50 break it, night 3)"],
        f"a broken Promise: counted, then named by its Department and its sentence, how many rows break it and which "
        f"night in a row this is ({block({**night, 'promises': one_broken}, since, now)[2:4]})")
    mixed = [answer("g", "not checked", None, why="42501: permission denied for function school_feed"),
             answer("few", "broken", 1), answer("chat-sends", "broken", 7, department="Friends and Chat"),
             answer("h", "not checked", None, nights=2, why="the read took over 10 s")] + kept[:2] + walked[:1]
    check(block({**night, "promises": mixed}, since, now)[2:7] == [
        "- Departments: 3 of 7 Promises kept, 2 broken, 2 not checked",
        "- Broken: Friends and Chat: chat-sends holds. (7 break it)",
        "- Broken: Schools and teams: few holds. (1 breaks it)",
        "- Not checked: Schools and teams: g holds. (42501: permission denied for function school_feed)",
        "- Not checked: Schools and teams: h holds. (the read took over 10 s, night 2)"],
        f"a Promise not checked is never counted kept and says why; the broken come first, the most rows first; a first "
        f"night says no night ({block({**night, 'promises': mixed}, since, now)[2:7]})")
    # A screen Promise (BP app learning-loops 35, the Screen walk): its broken line says where its still is.
    screen = {**answer("school-page-opens", "broken", 1, nights=2, screen=True), "sentence": "The school page opens and shows its games.",
              "still": "docs/night/2026-12-29/screen-walk/school-page-opens.png"}
    check(block({**night, "promises": kept + [screen]}, since, now)[2:4] == [
        "- Departments: 7 of 8 Promises kept, 1 broken, 0 not checked",
        "- Broken: Schools and teams: The school page opens and shows its games. (the screen did not open, night 2; "
        "still: docs/night/2026-12-29/screen-walk/school-page-opens.png)"],
        f"a broken screen: named by its sentence, with its still's path and no row count "
        f"({block({**night, 'promises': kept + [screen]}, since, now)[2:4]})")
    # Spec eval 4, through to the line: the Promise check's own answer for a read the database stopped at its limit.
    import promise_check
    late = RuntimeError("SUPABASE_RUN_READ_ONLY_QUERY: Bad request: Failed to run sql query: ERROR:  57014: canceling "
                        "statement due to statement timeout")

    def stopped(sql, limit):
        raise late
    slow = promise_check.answers([{"key": "schools-and-teams|own-games", "department": "Schools and teams",
                                   "sentence": "A school page shows only its own games.", "from": "school-feed 08",
                                   "check": "select id from public.teams, pg_sleep(12)", "bad": "insert into t values (1);"}],
                                 stopped, set())
    as_kept = [{**a, "nights": 1, "was": "kept", "screen": False, "checked_at": "2026-12-12T11:02:00+00:00"}
               for a in slow] + walked[:1]  # as private.keep_promise_answers keeps it
    check(block({**night, "promises": as_kept}, since, now)[2:4] == [
        "- Departments: 1 of 2 Promises kept, 0 broken, 1 not checked",
        "- Not checked: Schools and teams: A school page shows only its own games. (the read took over 10 s)"],
        f"eval 4: a check made to time out reads not checked on the line, never kept "
        f"({block({**night, 'promises': as_kept}, since, now)[2:4]})")
    # The Department loop's own lines (BP app learning-loops 33): after the Town data loop's, as the Nightly job runs
    # it; a Department it opened, by its row (key `opened|<department>`, its quote the Department and how many).
    opened = {"learned": [miss("fixed", loop="departments", key="opened|business-pages", quote="Business pages: 6 Promises"),
                          {**miss("fixed", loop="departments", key="opened|schools-and-teams", quote="Schools and teams: 6 Promises"),
                           "updated_at": "2026-12-05T08:20:00+00:00"},
                          miss("waiting", loop="departments", key="opened|groups", quote="Groups: not opened",
                               note="its screens need a signed-in test account (the map, Not yet specified)"),
                          miss("fixed", loop="departments", key="schools-and-teams|own-games", quote="50 break it, night 1")],
              "runs": [run("agents", misses=0, fixed=0), run("departments", misses=1, fixed=2), run("town_data", misses=0, fixed=0)],
              "loops": ["agents", "departments", "town_data"], "promises": kept}
    check(block(opened, since, now)[1:] == [
        "- Town data: 0 in, 0 fixed, 0 waiting, 0 Repeats", "- Department loop: 1 in, 2 fixed, 1 waiting, 0 Repeats",
        "- Agents: 0 in, 0 fixed, 0 waiting, 0 Repeats", "- Departments: 7 of 7 Promises kept, 0 broken, 0 not checked",
        "- Opened Business pages: 6 Promises",
        "- Waiting for your yes: Department loop: Groups: not opened (its screens need a signed-in test account (the map, "
        "Not yet specified))"],
        f"the Department loop's line comes after Town data's; a Department opened since the last report is said once, "
        f"after the Departments lines; one that waits says why ({block(opened, since, now)[1:]})")
    # The Hunt (BP app watch-every-place 82): its own block says whether it ran, and Jesse turns it on.
    hunted = {"learned": [miss("fixed", loop="hunt", key="part|sjprep.net", quote="Alice by Heart")],
              "runs": [run("town_data", misses=0, fixed=0), run("departments", misses=0, fixed=0)], "loops": ["departments", "hunt", "town_data"]}
    check(block(hunted, since, now)[1:] == ["- Town data: 0 in, 0 fixed, 0 waiting, 0 Repeats", "- Department loop: 0 in, 0 fixed, 0 waiting, 0 Repeats"],
          f"the Hunt turned off, or not run: no line here, whatever Misses it filed by hand ({block(hunted, since, now)[1:]})")
    hunted["runs"].append(run("hunt", misses=2, fixed=1))
    check(block(hunted, since, now)[2] == "- Hunt: 2 in, 1 fixed, 0 waiting, 0 Repeats",
          f"it ran: its line, after the Town data loop's as the Nightly job runs it ({block(hunted, since, now)[2]})")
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
