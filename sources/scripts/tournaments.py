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
- a site in St. Joseph or Collegeville (the town file's `here`): one Event for everyone, the whole tournament there, through the
  writer every other Event uses (BP app watch-every-place 74; Jesse, 2026-12-29). A `Made` line names it.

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
from read_events import LOCAL, clock  # noqa: E402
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


def make_site_events(db, t, text, teams, today, dry_run):
    """Makes one Event for each of the tournament's sites in town (`here`), for everyone, and yields the report's lines
    (Jesse, 2026-12-29, BP app watch-every-place 74). A site's Event is known by the tournament's page, its own link or a
    Mention's, or by the tournament's name in another host's live listing there. Before it begins it follows the page's
    first start and last day; one begun, taken out, called off or another host's stays as it is."""
    games = page_games(text, today)
    for site in dict.fromkeys(g["site"] for g in games if g["site"] not in t["sites"]):
        yield f"- {t['name']}: no site {site!r} in the town file, so it may be in town ({t['url']})"
    listed = write_judged.listed_in_db(db) if any(g["site"] in t.get("here", {}) for g in games) else []
    sport_at = {site: " and ".join(s for s in ("Boys", "Girls") if any(g["sex"] == s and g["site"] == site for g in games))
                + f" {t['sport']}" for site in t.get("here", {})}
    named, show = write_judged.words(t["name"]), lambda d: f"{d:%a %b} {d.day}"
    for site, town in t.get("here", {}).items():
        its, name = [g for g in games if g["site"] == site], t["sites"][site][0]
        if not its:
            continue
        first, last = min(its, key=lambda g: (g["day"], g["start"])), max(g["day"] for g in its)
        place = write_judged.place_of(name, t["host"], town)[0]
        there = [e for e in listed if e.get("place_entry_id") == place and not write_judged.is_game(e)]
        live = lambda e: (e["status"] == "approved" or write_judged.waits(e)) and not e.get("cancelled_at")
        old = next((e for e in there if t["url"] in (e.get("source_url"), *(m.get("source_url") for m in e.get("mentions") or []))), None) \
            or next((e for e in there if live(e) and not e.get("followers_only") and named <= write_judged.words(e["title"])
                     and abs((date.fromisoformat(str(e["event_date"])[:10]) - first["day"]).days) <= 7), None)
        if old and (not live(old) or old["source_name"] != t["host"]):
            continue
        if old and str(old["event_date"])[:10] < str(today):  # the writer takes no start that is past
            ends = write_judged.event_days(old)[1]
            if ends != last:
                yield f"- Not settled: {t['name']} at {old['location']} has begun and ends {show(ends)}, its page now says {show(last)} ({t['url']})"
            continue
        # Its sport in the title (the title-and-place skill), else its place: the Town feed shows one card for one host's
        # Events of one title (private.series_key), so two sites under one name would show as one.
        title = f"{t['name']}: {sport_at[site]}"
        if len(title) > write_judged.TITLE_MAX or list(sport_at.values()).count(sport_at[site]) > 1:
            title = f"{t['name']} at {write_judged.tidy_place(name)}"
        r = write_judged.plan([{
            "kind": "event", "title": title, "start": datetime.combine(first["day"], first["start"], LOCAL).isoformat(), "end": str(last),
            "place": name, "town": town, "area": "town" if town == TOWNS[DEFAULT]["display"] else "campus", "source_name": t["host"],
            "source_url": t["url"], "trust": "official", "size": "notable", "interest": "watch_sports",
            "source_uid": old["source_uid"] if old else f"tournament:{write_judged.team_id(t['name'])}:{first['day'].year}:{place}",
            "blurb": f"High school {sport_at[site].lower()}: {len(its)} game{'s' * (len(its) > 1)}, in a tournament played at"
                     f" {len(t['sites'])} gyms around the area."}], listed, today, write_judged.interest_ids(), teams=teams)
        what, why = r["outcomes"][0]
        if not dry_run and any(write_judged.payloads(r).values()):
            write_judged.apply(r, db)
        if what == "skipped" or what == "merged" and not old:
            yield f"- Not made: {t['name']} at {name}: {why}"
        elif what == "published":
            row = r["events"][0]["row"]
            yield (f"- Made: {row['title']} at {row['location']}, {show(first['day'])}, {row['start_time']}"
                   + (f", to {show(last)}" if last > first["day"] else "") + f"; it waits for its check ({t['url']})")
        elif old and (fix := {k: v for k, v in (r["events"][0].get("change") or {}).items() if k in ("event_date", "start_time")}):
            yield f"- Fixed: {t['name']} at {old['location']}: {main_source.said(fix, old)}, on its page ({t['url']})"


def keep(run_, dry_run=False, read=polite, pages=None):
    """The report's lines. Each page is read once a morning, and a finish run again says what the first one did."""
    part = run_.part(f"tournaments{'-dry-run' if dry_run else ''}.json", {"done": {}})
    teams = None
    for t in (TOWNS[DEFAULT].get("tournaments") or []) if pages is None else pages:
        if t["url"] in part.saved["done"]:
            continue
        lines, missing, why = [], [], lambda e: " ".join(str(e).split())[:200]
        try:
            teams = teams or write_judged.known_teams(run_.db)
            text = read(t["url"])
        except Exception as e:  # a page or a save that fails is one line, never a lost report
            lines.append(f"- {t['name']}'s page not read ({t['url']}): {why(e)}")
        else:
            try:
                lines, missing, n = one_page(run_.db, t, text, teams, run_.today, dry_run)
                if n:
                    lines.insert(0, f"- {t['name']}: {n} games to come on its page, {sum(ln.startswith('- Fixed') for ln in lines)} fixed in the app")
            except Exception as e:
                lines.append(f"- {t['name']}: its games not checked ({t['url']}): {why(e)}")
            try:
                for ln in make_site_events(run_.db, t, text, teams, run_.today, dry_run):
                    lines.append(ln)  # one at a time: those before a failed write stand
            except Exception as e:
                lines.append(f"- {t['name']}: its Event not written: {why(e)}")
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

    games_only = {**t, "here": {}}  # the sites' Events have their own checks below

    def go(rows, dry_run=False, answer="fixed", text=text, stamps=()):
        db = FakeDb(answers={"teams?": teams, "club_events?select=id,title": rows, "rpc/feed_judge": answer, "feed_judgments": list(stamps)})
        with tempfile.TemporaryDirectory() as tmp:
            r = Run(Path(tmp), today, db, minutes=None)
            got = keep(r, dry_run, lambda url: text, [games_only])
            ok(keep(r, dry_run, lambda url: 1 / 0, [games_only]) == got, "a finish run again reads no page twice and says the same")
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

    # An Event for each site in town (BP app watch-every-place 74), and none for the four sites in other towns.
    def make(on, listed=(), dry_run=False, page=t):
        db = FakeDb(answers={"teams?": teams, "rpc/listed_for_writer": list(listed)})
        lines = list(make_site_events(db, page, text, write_judged.known_teams(db), on, dry_run))
        return lines, [e for c in db.writes("rpc/apply_judged") for e in c[2]["p_events"]]

    said, made = make(today)
    facts = lambda e: tuple(e[k] for k in ("title", "event_date", "start_time", "end_at", "location", "place_entry_id"))
    ok([facts(e) for e in made] == [
        ("Granite City Classic: Girls Basketball", "2026-12-29", "10 AM", "2026-12-31T00:00:00-06:00", "CSB", "csb"),
        ("Granite City Classic: Boys Basketball", "2026-12-29", "12 PM", "2026-12-31T00:00:00-06:00", made[1]["location"], "sju")],
       f"one Event each for Saint Ben's and Saint John's, first game to last day: {[facts(e) for e in made]}")
    ok(all(e["status"] == "pending" and not e["followers_only"] and not e["team_ids"] and not e["sport"]
           and e["category"] == "watch_sports" and e["source_name"] == "Breakdown Sports USA" for e in made), "for everyone, no teams, waiting for its check (event_check.py)")
    ok("girls basketball: 14 games" in made[0]["description"] and "boys basketball: 12 games" in made[1]["description"],
       f"the About counts its games: {[e['description'] for e in made]}")
    ok(said == [f"- Made: Granite City Classic: {sex} Basketball at {p}, Tue Dec 29, {at}, to Wed Dec 30; it waits for its check ({t['url']})"
                for sex, p, at in (("Girls", "CSB", "10 AM"), ("Boys", made[1]["location"], "12 PM"))], f"the report names each: {said}")
    ok(make(today, dry_run=True) == (said, []), "a dry run names both and writes nothing")
    held = [dict(e, id=f"m{n}", cancelled_at=None, review_reason=None, found=True, about_written_at=None, judge_was={}, mentions=[])
            for n, e in enumerate(made)]
    ok(make(today, held) == ([], []), f"a second morning makes no copy: {make(today, held)}")
    ok(make(today, [dict(e, status="approved") for e in held]) == ([], []), "nor once its check has put it live")
    # The Town feed shows one card for one host's Events of one title (private.series_key): two sites never share one.
    db = FakeDb(answers={"teams?": teams})
    alike = text.replace("(G)", "(B)")
    list(make_site_events(db, t, alike, write_judged.known_teams(db), today, False))
    ok([e["title"] for c in db.writes("rpc/apply_judged") for e in c[2]["p_events"]] == ["Granite City Classic at CSB", "Granite City Classic at SJU"],
       "both sites alike: each says its place")
    second = date(2026, 12, 30)
    ok(make(second, held) == ([], []), "nor its second day, when its first game is another")
    hand = dict(held[0], source_uid="hand:granite-city-classic:2026", description="Seven varsity games each day.", start_time="10 AM")
    ok([e["place_entry_id"] for e in make(second, [hand])[1]] == ["sju"], "the hand-made one is Saint Ben's: only Saint John's is made")
    ok(make(second, [hand])[1][0]["start_time"] == "12 PM" and make(second, [hand])[1][0]["event_date"] == "2026-12-30",
       "found on its last day: from that day's first game")
    for off in ({"status": "rejected", "review_reason": "other"}, {"cancelled_at": "2026-12-24T00:00:00Z"}):
        ok(make(today, [dict(e, **off, start_time="9 AM") for e in held]) == ([], []), f"taken out or called off stays so: {off}")
    listing = dict(held[0], source_name="CSB", source_uid="123", source_url="https://www.csbsju.edu/classic",
                   mentions=[{"source_name": "Breakdown Sports USA", "source_url": t["url"], "source_uid": "x"}])
    ok([e["place_entry_id"] for e in make(second, [listing])[1]] == ["sju"], "the campus's own listing, already joined, is the one Event")
    game = dict(held[0], sport="Girls Basketball", title="Albany vs Sartell", team_ids=["albany", "sartell"], source_uid="hand:g")
    ok(len(make(today, [game])[1]) == 2, "a game listed from the page is not the tournament")
    moved, sent = make(today, [dict(held[0], start_time="9 AM"), held[1]])
    ok(len(sent) == 1 and sent[0]["start_time"] == "10 AM" and sent[0]["source_uid"] == held[0]["source_uid"]
       and moved == [f"- Fixed: Granite City Classic at CSB: start 9 AM to 10 AM, on its page ({t['url']})"],
       f"a new first start moves the Event, before it begins: {moved} {sent}")
    ok(make(today, page={**t, "here": {}}) == ([], []), "no site in town: no Event")
    for n, own in enumerate(({"title": "Granite City Classic Girls Basketball"}, {"start_time": "8 AM", "end_at": None}, {})):
        campus = dict(held[0], source_name="CSB", source_uid="9", source_url="https://www.csbsju.edu/classic", **own)
        for on in (today, second):
            ok([e["place_entry_id"] for e in make(on, [campus])[1]] == ["sju"], f"the campus's own listing in other words is the one Event: {n} {on}")
    gone = dict(held[0], source_name="CSB", source_uid="9", source_url="https://www.csbsju.edu/classic", status="rejected", review_reason="other")
    ok(any(ln.startswith("- Not made: Granite City Classic at College of Saint Benedict: into ") for ln in make(today, [gone])[0]),
       f"joined to a listing taken out: said, never silent: {make(today, [gone])[0]}")
    snow, sent = make(second, [dict(held[0], end_at="2026-12-30T06:00:00+00:00"), held[1]])
    ok(not sent and snow == [f"- Not settled: Granite City Classic at CSB has begun and ends Tue Dec 29, its page now says Wed Dec 30 ({t['url']})"],
       f"begun, with another last day: a line: {snow}")
    odd = make(today, page={**t, "sites": {k: v for k, v in t["sites"].items() if k != "SCSU"}})[0]
    ok(odd[0] == f"- Granite City Classic: no site 'SCSU' in the town file, so it may be in town ({t['url']})", f"a heading nobody named is said: {odd}")
    ok(not any("Hopkins" in ln or "Hill-Murray" in ln for ln in go(rows)[0]), "a game between two teams from away is not missing")

    # Through keep: the Event is made once a run, and a write that fails is a line beside the games' own.
    def whole(judged):
        db = FakeDb(answers={"teams?": teams, "club_events?select=id,title": rows, "rpc/feed_judge": "fixed", "rpc/apply_judged": judged})
        with tempfile.TemporaryDirectory() as tmp:
            r = Run(Path(tmp), today, db, minutes=None)
            got = keep(r, False, lambda url: text, [t])
            keep(r, False, lambda url: text, [t])
        return got, len(db.writes("rpc/apply_judged"))
    got, times = whole([])
    ok(times == 2 and sum(ln.startswith("- Made: ") for ln in got) == 2, f"a finish run again makes nothing twice: {times} {got}")

    def refuse(*_):
        raise RuntimeError("no such luck")
    real, main_source.write_time = main_source.write_time, refuse
    try:
        got, _ = whole([])
    finally:
        main_source.write_time = real
    ok(sum(ln.startswith("- Made: ") for ln in got) == 2 and any("games not checked" in ln for ln in got), f"a game's failed fix stops no Event: {got}")
    got, _ = whole(refuse)
    ok(any("Event not written" in ln for ln in got) and any(ln.startswith("- Fixed: apollo") for ln in got), f"a failed write is one line: {got}")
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
