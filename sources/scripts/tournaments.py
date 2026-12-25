#!/usr/bin/env python3
"""
tournaments.py: a tournament's own page settles its games (BP app watch-every-place 68; Jesse, 2026-12-25).

A school's calendar can hold a tournament game's old start and gym: Apollo vs Champlin Park said 8 PM at St. Cloud State on
the league's page and on both schools' calendars, and the organizer had moved it to 5:30 PM at Apollo. `keep`, a step of
`morning.py finish`, reads each page on the town file's `tournaments` once, through the registry's polite fetch, and holds
its games of today and later against the app's, by teams, sport and day:
- another start or place: the organizer's word wins, through the one time rule (main_source.time_rule, write_time), whose
  stamp keeps it when the school's calendar still says the old one. A start exactly 12 hours off is an AM/PM slip: a line.
- a game of a team with a page in the app (`teams.local`) that the app has in no form: a `Missing date` line, never written.

The page's shape is Breakdown Sports USA's: a site, a day, then a line a game: "-(B) 5:30pm || Champlin Park - vs. St. Cloud
Apollo -". Last year's scores lower on the page are past days.

  python3 sources/scripts/tournaments.py look           what it would do; nothing written
  python3 sources/scripts/tournaments.py --selftest
"""

import argparse, re, sys
from datetime import date, datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import main_source  # noqa: E402
import run  # noqa: E402
import write_judged  # noqa: E402
from event_parts import polite  # noqa: E402
from read_events import clock  # noqa: E402
from towns import DEFAULT, TOWNS  # noqa: E402
from write_judged import parse_clock  # noqa: E402

DAY = re.compile(r"^[A-Z][a-z]+ \d{1,2}, 20\d\d$")
# A final score can stand after each name ("STMA 70 - vs. Princeton: 65 -").
GAME = re.compile(r"^-?\s*\(([BG])\)\s*(\d{1,2}(?::\d\d)?\s*[ap]m)\s*\|\|\s*(.+?)[\s:]*\d*\s*-?\s+vs\.?\s+(.+?)[\s:]*\d*\s*-?$", re.I)


def page_games(text, today):
    """[{day, site, sex, start, teams}] of the page's games from today on."""
    out, site, day, before = [], None, None, ""
    for line in (" ".join(ln.split()) for ln in (text or "").splitlines()):
        if DAY.match(line):
            if not GAME.match(before):  # a site's second day comes right after its first day's games
                site = before
            day = datetime.strptime(line, "%B %d, %Y").date()
        elif (m := GAME.match(line)) and day and day >= today:
            out.append({"day": day, "site": site, "sex": {"B": "Boys", "G": "Girls"}[m[1].upper()],
                        "start": parse_clock(m[2]), "teams": [m[3], m[4]]})
        before = line
    return out


def in_app(game, ids, rows):
    """The app's Events for this game: the same sport that day, and every team of it the app knows."""
    return [r for r in rows if ids and str(r["event_date"])[:10] == str(game["day"]) and r.get("sport") == game["sport"]
            and ids <= set(r.get("team_ids") or [])]


def change(row, game, sites):
    """The columns the organizer's word changes. A site the town file doesn't name says nothing of the place."""
    fix, had = {}, None if row.get("all_day") else parse_clock(row.get("start_time"))
    if game["start"] != had:
        fix["start_time"] = clock(datetime.combine(game["day"], game["start"]))
        if row.get("end_at"):
            fix["end_at"] = None  # the old start's end; the page gives none
    names = sites.get(game["site"])
    if names and not any(n.lower() in (row.get("location") or "").lower() for n in names):
        fix["location"] = names[0]
    return fix


def slip(row, game):
    had = None if row.get("all_day") else parse_clock(row.get("start_time"))
    return had and (had.hour * 60 + had.minute - game["start"].hour * 60 - game["start"].minute) in (720, -720)


def one_page(db, t, text, teams, today, dry_run):
    """(the page's lines, its missing games' lines, how many games it lists from today on)."""
    games = [{**g, "sport": f"{g['sex']} {t['sport']}"} for g in page_games(text, today)]
    if not games:
        return [], [], 0
    rows = db.rest("GET", "club_events?select=id,title,status,cancelled_at,event_date,start_time,all_day,end_at,location,sport,"
                          f"team_ids,source_name&kind=eq.event&sport=like.*{main_source.q(t['sport'])}&event_date=gte.{min(g['day'] for g in games)}"
                          f"&event_date=lte.{max(g['day'] for g in games)}&limit=1000") or []
    lines, missing = [], []
    for g in games:
        said = [(t.get("teams") or {}).get(n, n) for n in g["teams"]]
        found = [write_judged.team_of(n, teams, False, {}) for n in said]
        ids = {f[0] for f in found if f}
        held = in_app(g, ids, rows)
        when = f"{g['day']:%a %b} {g['day'].day}"
        if not held:
            if ids & teams.local:
                missing.append(f"- Missing date: {g['sport']}, {said[0]} vs {said[1]}, {when}, {clock(datetime.combine(g['day'], g['start']))}"
                               f" at {g['site']}, on {t['name']}'s page ({t['url']}), not in the app")
            continue
        live = [r for r in held if r["status"] == "approved" and not r.get("cancelled_at")]
        if len(live) != 1:
            continue  # taken out, called off or waiting; or a team's two games that day, one of them unnamed here
        r = live[0]
        fix = change(r, g, t.get("sites") or {})
        if not fix:
            continue
        what = f"{r['title']}, {when}: {main_source.said({k: v for k, v in fix.items() if k != 'end_at'}, r)}"
        if "start_time" in fix and slip(r, g):
            lines.append(f"- Not settled: {what}, on {t['name']}'s page ({t['url']}), 12 hours off")
            continue
        fix, no = main_source.time_rule(db, r, fix, main_source.BY_TOURNAMENT)
        if not no:
            if "location" in fix:
                fix["place_entry_id"] = write_judged.place_of(fix["location"], r.get("source_name"))[0]
            got = "fixed" if dry_run else main_source.write_time(db, r, fix, main_source.BY_TOURNAMENT, f"{t['name']}'s page ({t['url']}): {what}")
            no = None if got == "fixed" else f"the database left it ({got})"
        lines.append(f"- {'Not settled' if no else 'Fixed'}: {what}, on {t['name']}'s page ({t['url']})" + (f", but {no}" if no else ""))
    return lines, missing, len(games)


def keep(run_, dry_run=False, read=polite, pages=None):
    """The report's lines. Each page is read once a morning, and a finish run again says what the first one did."""
    part = run_.part(f"tournaments{'-dry-run' if dry_run else ''}.json", {"done": {}})
    teams = None
    for t in (TOWNS[DEFAULT].get("tournaments") or []) if pages is None else pages:
        if t["url"] in part.saved["done"]:
            continue
        try:
            teams = teams or write_judged.known_teams(run_.db)
            lines, missing, n = one_page(run_.db, t, read(t["url"]), teams, run_.today, dry_run)
        except Exception as e:  # a page or a save that fails is one line, never a lost report
            lines, missing, n = [f"- {t['name']}'s page not read ({t['url']}): {' '.join(str(e).split())[:200]}"], [], 0
        if n:
            lines.insert(0, f"- {t['name']}: {n} games to come on its page, {sum(ln.startswith('- Fixed') for ln in lines)} fixed in the app")
        part.saved["done"][t["url"]] = [lines, missing]
        part.save()
    got = list(part.saved["done"].values())
    lines, missing = [ln for g in got for ln in g[0]], [ln for g in got for ln in g[1]]
    return (["Tournaments:"] + lines if lines else []) + (["Missing dates:"] + missing if missing else [])


def selftest():
    import tempfile
    from morning_run import FakeDb, Run
    checks, today = [], date(2026, 12, 25)
    ok = lambda cond, why: checks.append((bool(cond), why))
    # The Granite City Classic as its page listed it on 2026-12-25, and the app's rows of that morning, before the fixes.
    text = (Path(__file__).parent / "samples" / "granite-city-classic.txt").read_text()
    games = page_games(text, today)
    ok(len(games) == 56, f"both days' games, last year's scores left out: {len(games)}")
    champ = next(g for g in games if "Champlin Park" in g["teams"] and g["day"].day == 30)
    ok((champ["site"], champ["sex"], str(champ["start"]), champ["teams"])
       == ("St. Cloud Apollo High School", "Boys", "17:30:00", ["Champlin Park", "St. Cloud Apollo"]), f"a line read: {champ}")
    ok({g["site"] for g in games} == {"SCSU", "St. John's", "Sartell St. Stephen", "College of St Benedict",
                                      "St. Cloud Apollo High School", "Sauk Rapids-Rice"}, "each site keeps both its days")
    ok(page_games(text, date(2026, 12, 31)) == [], "over: nothing to hold against the app")
    ok([g["teams"] for g in page_games("SCSU\nDecember 29, 2026\n-(B) 12:30pm || STMA 70 - vs. Princeton: 65 -", today)]
       == [["STMA", "Princeton"]], "a score is no part of a name")

    t = next(t for t in TOWNS[DEFAULT]["tournaments"] if t["name"] == "Granite City Classic")
    names = {"apollo": "St. Cloud Apollo", "sauk-rapids-rice": "Sauk Rapids-Rice", "sartell": "Sartell", "rocori": "ROCORI",
             **{write_judged.team_id(n): n for n in ("Champlin Park", "West Fargo Horace", "Albany", "Holdingford", "Montevideo",
                "Spring Lake Park", "St. Croix Prep", "Grand Rapids", "Spectrum", "North Branch", "Hope Academy", "Princeton",
                "Big Lake", "Anoka", "Goodhue", "Royalton", "Irondale", "St. Cloud", "Pequot Lakes", "Duluth East", "Dawson-Boyd",
                "St. Michael-Albertville")}}
    local = ("apollo", "sauk-rapids-rice", "sartell", "rocori")
    teams = [{"id": i, "name": n, "local": i in local} for i, n in names.items()]
    row = lambda n, day, start, sport, ids, place, **kw: {
        "id": f"e{n}", "title": " vs ".join(ids), "status": "approved", "cancelled_at": None, "event_date": f"2026-12-{day}",
        "start_time": start, "all_day": False, "end_at": None, "location": place, "sport": sport, "team_ids": ids, "source_name": "School", **kw}
    sju, scsu, apollo = "SJU, Sexton Arena, Collegeville", "St Cloud State University", "St. Cloud Apollo High School Gym"
    boys, girls = "Boys Basketball", "Girls Basketball"
    rows = [row(n, *r) for n, r in enumerate((
        (30, "8 PM", boys, ["apollo", "champlin-park"], scsu),
        (29, "3:15 PM", boys, ["rocori", "st-croix-prep"], "Guild Hall, Collegeville"),
        (29, "1:30 PM", girls, ["spring-lake-park", "duluth-east"], "Sartell High School"),
        (29, "3:15 PM", girls, ["sartell", "anoka"], "Sartell High School"),
        (29, "4:45 PM", girls, ["albany", "goodhue"], "Sartell High School"),
        (29, "8 PM", boys, ["albany", "grand-rapids"], "SJU, Collegeville"),
        (29, "4:45 PM", boys, ["holdingford", "spectrum"], sju),
        (29, "6:30 PM", boys, ["sartell", "west-fargo-horace"], sju),
        (29, "8:30 PM", boys, ["apollo", "spring-lake-park"], scsu),
        (29, "2 PM", boys, ["dawson-boyd", "hope-academy"], scsu),
        (29, "7 PM", boys, ["montevideo", "sauk-rapids-rice"], "St Cloud State University Halenbeck Hall"),
        (29, "4:45 PM", girls, ["st-cloud", "irondale"], "St. Cloud Apollo High School"),
        (29, "3 PM", girls, ["royalton", "sauk-rapids-rice"], apollo),
        (30, "6 PM", girls, ["albany", "sartell"], "CSB"),
        (30, "1:45 PM", girls, ["holdingford", "pequot-lakes"], "Sauk Rapids-Rice High School"),
        (30, "6:45 PM", girls, ["sauk-rapids-rice", "big-lake"], "Sauk Rapids-Rice High School"),
        (30, "4:45 PM", boys, ["rocori", "north-branch"], "SJU Donald McNeely Spectrum, Collegeville"),
        (30, "1:30 PM", boys, ["princeton", "grand-rapids"], "SJU, Sexton Arena"),
        (30, "3:15 PM", boys, ["spring-lake-park", "st-michael-albertville"], sju),
        (30, "6:30 PM", boys, ["holdingford", "hope-academy"], sju),
        (30, "8 PM", boys, ["albany", "sartell"], sju),
        (30, "2:15 PM", girls, ["st-croix-prep", "royalton"], apollo)))]
    # Sauk Rapids-Rice's JV plays Horace that day too: another sport line, so varsity is still missing.
    rows.append(row(90, 30, "11:30 AM", "Boys Basketball · JV", ["sauk-rapids-rice", "west-fargo-horace"], scsu))

    def go(rows, dry_run=False, answer="fixed", text=text, stamps=()):
        db = FakeDb(answers={"teams?": teams, "club_events?select=id,title": rows, "rpc/feed_judge": answer, "feed_judgments": list(stamps)})
        with tempfile.TemporaryDirectory() as tmp:
            r = Run(Path(tmp), today, db, minutes=None)
            got = keep(r, dry_run, lambda url: text, [t])
            ok(keep(r, dry_run, lambda url: 1 / 0, [t]) == got, "a finish run again reads no page twice and says the same")
        return got, [c[2]["p_row"] for c in db.writes("rpc/feed_judge")]

    got, wrote = go(rows)
    ok(len(wrote) == 1 and wrote[0]["event_id"] == "e0" and wrote[0]["read_as"] == "tournament page"
       and {k: wrote[0]["fix"].get(k) for k in ("start_time", "location", "place_entry_id")}
       == {"start_time": "5:30 PM", "location": "St. Cloud Apollo High School", "place_entry_id": "apollo-high-school"},
       f"one of the 22 changed, start and place, stamped: {wrote}")
    ok(got[:3] == ["Tournaments:", "- Granite City Classic: 56 games to come on its page, 1 fixed in the app",
                   f"- Fixed: apollo vs champlin-park, Wed Dec 30: start 8 PM to 5:30 PM; place {scsu} to St. Cloud Apollo High School,"
                   f" on Granite City Classic's page ({t['url']})"], f"the report names it: {got}")
    ok(got[3:] == ["Missing dates:", "- Missing date: Boys Basketball, Sauk Rapids-Rice vs West Fargo Horace, Wed Dec 30, 1:15 PM at SCSU,"
                                     f" on Granite City Classic's page ({t['url']}), not in the app"], f"one game missing, no other: {got[3:]}")
    ok(go(rows, dry_run=True) == (got, []), "a dry run says the same and writes nothing")
    fixed = [dict(rows[0], start_time="5:30 PM", location="St. Cloud Apollo High School"), *rows[1:]]
    ok(go(fixed)[1] == [] and len(go(fixed)[0]) == 4, "the next morning: nothing to fix, the missing game still named")
    asked = FakeDb(answers={"teams?": teams})
    one_page(asked, t, "SCSU\nDecember 30, 2026\n-(B) 1:15pm || A - vs. B -\nSt. John's\nDecember 29, 2026\n-(B) 1:30pm || C - vs. D -",
             write_judged.known_teams(asked), today, True)
    ok("event_date=gte.2026-12-29&event_date=lte.2026-12-30" in asked.calls[-1][1], "a later day listed first: every day is still asked for")
    ok("Not settled" in go(rows, answer="left")[0][2], "the database leaves it: said, not claimed")
    ok(go([dict(rows[0], start_time="5:30 AM"), *rows[1:]])[1] == [], "12 hours off is a slip: a line, no write")
    late = go([dict(rows[0], end_at="2026-12-31T04:00:00+00:00"), *rows[1:]])[1]
    ok("end_at" in late[0]["fix"] and late[0]["fix"]["end_at"] is None, "the old start's end goes with it")
    held = go(rows, stamps=[{"was": {"start_time": "5:30 PM"}}])
    ok(held[1] == [] and "the post wins" in held[0][2], "the host's own post wins over the organizer's page")
    for off in ({"status": "rejected"}, {"cancelled_at": "2026-12-24T00:00:00Z"}):
        got, wrote = go([dict(rows[0], **off), *rows[1:]])
        ok(not wrote and not any("Champlin" in ln for ln in got), f"taken out or called off: neither fixed nor missing: {off}")
    ok(go(rows, text="Nothing posted yet")[0] == [], "no games on the page: no line")
    with tempfile.TemporaryDirectory() as tmp:
        down = keep(Run(Path(tmp), today, FakeDb(answers={"teams?": teams}), minutes=None), False, lambda url: 1 / 0, [t])
    ok(down[0] == "Tournaments:" and "not read" in down[1], f"a page that fails is a line: {down}")
    for good, why in checks:
        if not good:
            print(f"FAIL  {why}")
    print(f"{sum(c for c, _ in checks)} passed, {sum(not c for c, _ in checks)} failed")
    return all(c for c, _ in checks)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["look"])
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    if a.step == "look":
        import tempfile
        from morning_run import Run
        from read_events import LOCAL
        with tempfile.TemporaryDirectory() as tmp:
            print("\n".join(keep(Run(Path(tmp), datetime.now(LOCAL).date(), run.Supabase(), minutes=None), True)) or "nothing to say")
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
