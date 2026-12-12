#!/usr/bin/env python3
"""The Game watch (BP app learning-loops 24 and 25): every game of the next 7 days, all levels, checked so one that
won't show in the Town feed or won't go live is named, with why, before game day.

    python3 sources/scripts/game_watch.py              one Miss per failure, a JSON line each, in the ledger's shape
    python3 sources/scripts/game_watch.py --event ID [--reread items.jsonl]
                                                       one game's Misses read now, each with its fix (SQL) or none, and
                                                       a stats file to save; exits 1 while a Miss is left (the night's
                                                       red, then green; read_events.py --items writes the re-read)
    python3 sources/scripts/game_watch.py --selftest   the 5 evals (spec 24) and the checks, no network
"""
import json, re, sys
from datetime import date, datetime, timedelta, timezone
from urllib.parse import urlparse
from zoneinfo import ZoneInfo

LOCAL = ZoneInfo("America/Chicago")
# The games the live-scores job follows and their SIDEARM folder and sport: private.sidearm_file, compared by morning.py's
# self-test with the newest migration that defines it. live_games reads only a start like CLOCK_START, and one such game
# a school plays a day.
LIVE_SPORTS = dict([("SJU Athletics/Football", "csbsju/football"), ("SJU Athletics/Soccer", "csbsju/msoc"),
                    ("SJU Athletics/Basketball", "csbsju/mbball"), ("CSB Athletics/Soccer", "csb/wsoc"),
                    ("CSB Athletics/Volleyball", "csb/wvball"), ("CSB Athletics/Basketball", "csb/wbball"),
                    ("SJU Athletics/Hockey", "csbsju/mhockey"), ("CSB Athletics/Hockey", "csb/whockey")])  # gitleaks:allow (a "Hockey" key)
# Each school's id in SIDEARM's list, as live-scores' SITES has them: New York's St. John's (62) plays the same sports.
SIDEARM_SCHOOLS = {"SJU Athletics": 1115, "CSB Athletics": 1111}
SIDEARM_LIST = "https://aggregation-service.sidearmsports.com/services/games.ashx"
CLOCK_START = re.compile(r"^(\d{1,2})(?::(\d{2}))?\s*([ap])\.?m\.?$")
COLLEGE = re.compile(r"^(SJU|CSB) ")  # SJU's and CSB's sources: a college game, the only kind with a live source
NO_ID_BY = timedelta(hours=3)  # CSB's feed gets its game id on game day; still none this close to the start is a Miss
RANKED = re.compile(r"#|^\s*\d+\s")  # a ranking read into the sport ("#15 Hockey", CSB's, 2026-12-04); "7th Grade" is not
CONTROL = re.compile(r"[\x00-\x1f\x7f\x85\u2028\u2029]")  # a newline in scraped text would end an SQL comment


def unranked(sport):
    """The sport with a "#15" ranking taken out, as live_games would read it."""
    return re.sub(r"#\d+\s*", "", sport or "").strip()


def sql_text(v):
    """A scraped value as an SQL literal on one line: each control char spelled chr(n), so the value stays exact."""
    return "'" + CONTROL.sub(lambda m: f"' || chr({ord(m[0])}) || '", str(v).replace("'", "''")) + "'"


def one_line(v):
    """Scraped text for an SQL comment: control chars and newlines become spaces."""
    return " ".join(CONTROL.sub(" ", str(v)).split())


def check(rows, teams, now, listed=None, robots_ok=lambda url: True):
    """[(check, team id, row, why)] for each failure. rows: club_events with team_ids; teams: {id: {"logo", "local"}}."""
    rows = kept(rows)
    shown = [r for r in rows if r.get("status") == "approved"]
    same = lambda r: [o for o in shown if o["event_date"] == r["event_date"] and teams_of(o) == teams_of(r)
                      and unranked(o.get("sport")).lower() == unranked(r.get("sport")).lower()]  # JV and varsity are two
    out = []
    for r in rows:
        ids = r.get("team_ids") or []
        name = lambda t: (teams.get(t) or {}).get("name") or t
        ours = (sorted(t for t in ids if (teams.get(t) or {}).get("local")) or sorted(ids) or ["none"])[0]
        for t in ids:
            if not (teams.get(t) or {}).get("logo"):
                out.append(("logo", t, r, f"{name(t)} has no logo"))
        live = ", not followed live" if followed(r) else ""  # a high school game never goes live: no source for it
        if r.get("status") != "approved":
            out.append(("status", ours, r, f"{r.get('status')}: not in the Town feed{live}"))
        ranked = RANKED.search(r.get("sport") or "#")
        if ranked:
            out.append(("sport", ours, r, f"its sport reads {r.get('sport')!r}: not followed live"))
        if r in shown and len(same(r)) > 1:
            out.append(("doubled", ours, r, f"{len(same(r))} games that day: " + ("not followed live" if live else
                                                                                   "it shows twice in the Town feed")))
        if not starts(r):
            out.append(("start", ours, r, "no start time" + (": not followed live" if live else "")))
        if not followed(r):
            continue  # live checks are for the sports the live scores follow, at the colleges (spec 24)
        if f"{r['source_name']}/{unranked(r.get('sport'))}" not in LIVE_SPORTS:
            if not ranked:
                out.append(("stats", ours, r, f"{r['source_name']} is not a source the live scores follow"))
            continue
        got = (listed or {}).get(r["id"], "not asked")
        times = sorted({listed_at(x) for x in got if listed_at(x)}) if isinstance(got, list) else []
        if times and starts(r) and starts(r) not in times:
            out.append(("start", ours, r, f"SIDEARM lists {' or '.join(clock(t) for t in times)}, "
                                          f"our row {r['start_time']}: live from the wrong time"))
        why = stats_problem(got, starts(r), now, robots_ok)
        if why:
            out.append(("unread" if why.startswith("SIDEARM's list not read") else "stats", ours, r, why))
    return out


def fixes(event, rows, teams, now, listed=None, reread=None, robots_ok=lambda url: True):
    """[(check, why, the SQL that fixes it or None)] for one game's Misses, read now: what the Town data loop's night
    lands as a `_loop_` data migration (learning-loops 26). A sport with a ranking read into it is set back; a game
    written twice loses its copy (the school's own calendar's is kept: live scores follow it); a start time is set
    when the school's calendar read again (`reread`: {source_uid: its start}) gives a clock time that SIDEARM, when it
    lists the game, agrees with. A stats file SIDEARM lists now is saved ahead, as live-scores' save_live_feed would.
    A logo is team_logos.py's; anything else waits for Jesse (None)."""
    q = sql_text
    found = [(c, r, why) for c, _, r, why in check(rows, teams, now, listed, robots_ok) if r["id"] == event and c != "unread"]
    out = []
    for c, r, why in found:
        sql = None
        if c == "sport":
            clean = unranked(re.sub(r"^\s*\d+\s+", "", r["sport"] or ""))
            sql = clean and f"update public.club_events set sport = {q(clean)} where id = {q(r['id'])} and sport = {q(r['sport'])};"
        elif c == "doubled":
            twins = [o for o in kept(rows) if o.get("status") == "approved" and o["event_date"] == r["event_date"]
                     and teams_of(o) == teams_of(r) and unranked(o.get("sport")).lower() == unranked(r.get("sport")).lower()]
            keep = min(twins, key=lambda o: (f"{o['source_name']}/{o.get('sport')}" not in LIVE_SPORTS, not starts(o), o["id"]))
            sql = len(twins) > 1 and keep is not r and (
                f"update public.club_events set status = 'rejected', review_reason = 'other' where id = {q(r['id'])} and "
                f"status = 'approved'; -- {one_line(r['title'])}, {day_of(r)}. Kept {one_line(keep['id'][:8])}.") or None
        elif c == "start":
            said = (reread or {}).get(r.get("source_uid"))
            got = (listed or {}).get(r["id"])
            times = {clock(listed_at(x)) for x in got if listed_at(x)} if isinstance(got, list) else set()
            if said and CLOCK_START.match(said.lower()) and said != r.get("start_time") and (not times or said in times):
                was = f"= {q(r['start_time'])}" if r.get("start_time") else "is null"
                sql = ("do $$ begin alter table public.club_events disable trigger club_events_moved; update "
                       f"public.club_events set start_time = {q(said)} where id = {q(r['id'])} and start_time {was}; "
                       "alter table public.club_events enable trigger club_events_moved; end $$;")
        out.append((c, why, sql))
    r = next((r for r in rows if r["id"] == event), None)
    got = (listed or {}).get(event)
    url = next((f for f in map(stat_file, got) if f and f != "later"), None) if isinstance(got, list) else None
    if r and url and followed(r) and not any(c == "stats" for c, _, _ in out):
        out.append(("save", "SIDEARM lists its stats file now", f"select public.save_live_feed({q(event)}, {q(url)});"))
    return out


def teams_of(r):
    return frozenset(r.get("team_ids") or [])


def kept(rows):
    """The rows that are games to check: none taken out, and no copy not shown beside its shown game (another source's,
    a pending "#15 Hockey"): that game shows."""
    rows = [r for r in rows if r.get("status") != "rejected"]
    shown = [r for r in rows if r.get("status") == "approved"]
    return [r for r in rows if r in shown or not any(teams_of(o) == teams_of(r) and o["event_date"] == r["event_date"]
                                                      and o.get("start_time") == r.get("start_time") for o in shown)]


def followed(r):
    """A college game of a sport the live scores follow, under whatever name its source gave it."""
    return bool(COLLEGE.match(r.get("source_name") or "")) and any(k.endswith(f"/{unranked(r.get('sport'))}")
                                                                   for k in LIVE_SPORTS)


def misses(found, now):
    """check()'s failures as Miss lines in the ledger's shape (learning-loops 02), kind `game`, key the check and the team,
    so the same team missing its logo twice is a Repeat. A list SIDEARM didn't answer is no Miss of the game."""
    return [{"loop": "town_data", "kind": "game", "key": f"game|{c}|{t}", "at": now.astimezone(timezone.utc).isoformat(),
             "event": r["id"], "why": why,
             "quote": f"{r['title']}, {day_of(r)} {r.get('start_time') or 'no time'}: {why}"}
            for c, t, r, why in found if c != "unread"]


def day_of(r):
    d = date.fromisoformat(r["event_date"])
    return f"{d:%a %b} {d.day}"


def load(db, today):
    """The next 7 days' games (rows) and every team ({id: {name, logo, local}}), read live."""
    from db import every_row
    rows = every_row(db, "club_events?select=id,title,event_date,start_time,status,source_name,sport,team_ids,source_uid"
                         f"&team_ids=not.is.null&cancelled_at=is.null&final_score=is.null&status=neq.rejected"
                         f"&event_date=gte.{today}&event_date=lte.{today + timedelta(days=7)}&order=event_date,id")
    teams = {t["id"]: {"name": t["name"], "logo": bool(t.get("logo_url")), "local": bool(t.get("local"))}
             for t in every_row(db, "teams?select=id,name,logo_url,local&order=id")}
    return rows, teams


def sidearm(rows, today, get):
    """{Event id: SIDEARM's listed games of our school and sport that day, or the error reading it} for each followed
    game from 2 days out (SIDEARM lists a game 2 or 3 days ahead: its list of 2026-12-04 held none past Dec 7), read 3
    hours either side of our start (a Saturday's whole day is past the reader's 2 MB)."""
    out, at = {}, lambda t: f"{t.astimezone(timezone.utc):%Y-%m-%dT%H:%M:%SZ}"
    for r in kept(rows):
        key, start = f"{r['source_name']}/{r.get('sport')}", starts(r)
        if key not in LIVE_SPORTS or not start or (start.date() - today).days > 2:
            continue
        sport = LIVE_SPORTS[key].split("/")[1]
        try:
            got = json.loads(get(f"{SIDEARM_LIST}?livestats=1&start_date={at(start - timedelta(hours=3))}"
                                 f"&end_date={at(start + timedelta(hours=3))}")[1])["data"]
        except Exception as e:
            out[r["id"]] = e
            continue
        out[r["id"]] = [x for x in (got if isinstance(got, list) else []) if (x.get("sport") or {}).get("shortname") == sport
                        and SIDEARM_SCHOOLS[r["source_name"]] in [(x.get(t) or {}).get("school_global_id")
                                                                  for t in ("home_team", "away_team")]
                        and listed_at(x) and listed_at(x).date() == start.date()]
    return out


def event_main(event, items=None):
    """--event: one game's fixes as JSON lines; exit 1 while it has a Miss ("save" is none)."""
    import run
    from db import Db
    now = datetime.now(LOCAL)
    rows, teams = load(Db(), now.date())
    reread = {}
    for line in open(items) if items else ():
        it = json.loads(line)
        if it.get("source_uid") and "T" in (it.get("start") or "") and not it.get("all_day"):
            reread[it["source_uid"]] = clock(datetime.fromisoformat(it["start"]).astimezone(LOCAL))
    found = fixes(event, rows, teams, now, sidearm(rows, now.date(), run.fetch), reread, run.robots_ok)
    for c, why, sql in found:
        print(json.dumps({"event": event, "check": c, "why": why, "fix": sql}))
    left = [c for c, _, _ in found if c != "save"]
    print(f"game_watch.py: {len(left)} Misses left on {event}" + (f" ({', '.join(left)})" if left else ""), file=sys.stderr)
    sys.exit(1 if left else 0)


def main():
    import run
    from db import Db
    now = datetime.now(LOCAL)
    rows, teams = load(Db(), now.date())
    found = check(rows, teams, now, sidearm(rows, now.date(), run.fetch), run.robots_ok)
    lines = misses(found, now)
    for m in lines:
        print(json.dumps(m))
    unread = [f"{r['title']}: {why}" for c, _, r, why in found if c == "unread"]
    print(f"game_watch.py: {len(lines)} Misses in {len(kept(rows))} games of the next 7 days"
          + (f"; {'; '.join(unread)}" if unread else ""), file=sys.stderr)


def starts(r):
    """The game's start as live_games reads it, or None."""
    clock = CLOCK_START.match((r.get("start_time") or "").strip().lower())
    if not clock:
        return None
    day = date.fromisoformat(r["event_date"])
    return datetime(day.year, day.month, day.day, int(clock[1]) % 12 + 12 * (clock[3] == "p"), int(clock[2] or 0),
                    tzinfo=LOCAL)


def listed_at(x):
    """A listed game's start, local, or None."""
    utc = (x.get("date_info") or {}).get("datetime_utc")
    return datetime.fromisoformat(utc.replace("Z", "+00:00")).astimezone(LOCAL) if utc else None


def clock(t):
    return f"{t:%-I:%M %p}".replace(":00 ", " ")


def stats_problem(listed, start, now, robots_ok):
    """Why the live scores can't read the game's stats, from SIDEARM's list of it, or None. listed: the list's games of
    our school and sport that day, the error reading it, or "not asked" (more than 2 days out, no start time)."""
    if isinstance(listed, str):
        return None
    if isinstance(listed, Exception):
        return f"SIDEARM's list not read: {' '.join(str(listed).split())[:120]}"
    if not listed:
        return "not in SIDEARM's list: score at the final only"
    files = [stat_file(x) for x in listed]
    url = next((f for f in files if f and f != "later"), None)
    if url is None and "later" not in files:
        page = urlparse((listed[0].get("media") or {}).get("livestats") or "").netloc or "no live page"
        return f"stats on {page}, not SIDEARM's: score at the final only"
    if url and not robots_ok(url):
        return f"{urlparse(url).netloc}'s robots.txt refuses its stats file"
    if url is None and start and start - now <= NO_ID_BY:
        return "its school's feed has no game id yet: score from the push, no player stats"
    return None


def stat_file(x):
    """A listed game's stat-crew file, as live-scores' fileOf finds it: its feed; with no feed (SJU's games), the live
    page's site's /api/livestats with the list's id; "later" for a feed still without its id (CSB's, until game day);
    None for stats kept off SIDEARM (StatBroadcast, Presto)."""
    media = x.get("media") or {}
    feed = media.get("livestats_feed")
    if feed:
        return feed if re.fullmatch(r"https://[a-z0-9.-]+/api/livestats\?game_id=\d+", feed) else "later"
    page = re.match(r"https://([a-z0-9.-]+)/sidearmstats/", media.get("livestats") or "")
    return f"https://{page[1]}/api/livestats?game_id={x['id']}" if page and x.get("id") else None


# --- Self-test ----------------------------------------------------------------------------------------------------

def at(stamp):
    return datetime.fromisoformat(stamp).replace(tzinfo=LOCAL)


def game(id, title, day, start, source, sport, team_ids, status="approved"):
    return {"id": id, "title": title, "event_date": day, "start_time": start, "status": status, "source_name": source,
            "sport": sport, "team_ids": team_ids}


def listing(i, utc, sport, home, away, page, feed=None):
    """One game in SIDEARM's list, as its aggregation service answers."""
    return {"id": i, "date_info": {"datetime_utc": utc}, "sport": {"shortname": sport},
            "media": {"livestats": page, "livestats_feed": feed},
            "home_team": {"school_global_id": home}, "away_team": {"school_global_id": away}}


CSB_OLAF, SJU_OLAF = "9ce196e5-6a3c-4c5e-9d65-000000000000", "a061c501-0000-0000-0000-000000000000"
# Dec 5's SJU and CSB basketball rows at St. Olaf, as they stood: each school's game and the copies taken out.
DEC_5 = [game(CSB_OLAF, "CSB Basketball vs St. Olaf", "2026-12-05", "3 PM", "CSB Athletics", "Basketball",
              ["saint-benedict", "st-olaf"]),
         game("cfa2cff5", "CSB Basketball vs St. Olaf", "2026-12-05", "3 PM", "CSB Athletics", "Basketball",
              ["saint-benedict", "st-olaf"], "rejected"),
         game(SJU_OLAF, "SJU Basketball vs St. Olaf", "2026-12-05", "5 PM", "SJU Athletics", "Basketball",
              ["saint-johns", "st-olaf"]),
         game("f1effa0d", "SJU Basketball vs St. Olaf", "2026-12-05", "1 PM", "SJU Athletics", "Basketball",
              ["saint-johns", "st-olaf"], "rejected"),
         game("34c1b3c9", "SJU Basketball vs St. Olaf", "2026-12-05", "5 PM", "SJU Athletics", "Basketball",
              ["saint-johns", "st-olaf"], "rejected")]

TEAMS = {t:{"logo": True, "local": t in ("saint-johns", "saint-benedict")}
         for t in ("saint-johns", "saint-benedict", "st-olaf", "st-scholastica", "uw-whitewater")}

# Each case: the real rows of its day (club_events, read 2026-12-12), its moment, SIDEARM's list as it stood, and the
# checks it must fail. The good game must fail none.
EVALS = [
    ("UW-Whitewater vs SJU, Dec 12: no logo, waiting_logo", "22b0456f-0000-0000-0000-000000000000", {"logo", "status"},
     dict(rows=[game("22b0456f-0000-0000-0000-000000000000", "UW-Whitewater Football vs SJU", "2026-12-12", "12 PM",
                     "SJU Athletics", "Football", ["uw-whitewater", "saint-johns"], "waiting_logo")],
          teams={**TEAMS, "uw-whitewater": {"logo": False, "local": False}}, now=at("2026-12-12T10:00"))),
    # game-card 44: CSB's ranking read into the sport of 28 hockey games; set back to "Hockey" live that day.
    ("CSB hockey, Dec 4: sport '#15 Hockey'", "60d83048-0000-0000-0000-000000000000", {"sport"},
     dict(rows=[game("60d83048-0000-0000-0000-000000000000", "St. Scholastica #15 Hockey vs CSB", "2026-12-04", "6 PM",
                     "CSB Athletics", "#15 Hockey", ["st-scholastica", "saint-benedict"])],
          teams=TEAMS, now=at("2026-12-04T09:00"))),
    # game-card 44: CSB's feed still had no id at tip-off (`gobennies.com/api/livestats?game_id=`, SIDEARM's 21234).
    ("CSB vs St. Olaf basketball, Dec 5: feed with no game_id", CSB_OLAF, {"stats"},
     dict(rows=DEC_5, teams=TEAMS, now=at("2026-12-05T13:00"),
          listed={CSB_OLAF: [listing(21234, "2026-12-05T21:00:00Z", "wbball", 1111, 1132,
                                     "https://gobennies.com/sidearmstats/wbball/summary",
                                     "https://gobennies.com/api/livestats?game_id=")]})),
    # game-card 44: on game day SIDEARM's list had it at 1 PM, our row and CSB's calendar at 3 PM; the card went live in
    # the 4th quarter.
    ("Dec 5: SIDEARM lists 1 PM, our row 3 PM", CSB_OLAF, {"start"},
     dict(rows=DEC_5, teams=TEAMS, now=at("2026-12-05T09:00"),
          listed={CSB_OLAF: [listing(21234, "2026-12-05T19:00:00Z", "wbball", 1111, 1132,
                                     "https://gobennies.com/sidearmstats/wbball/summary",
                                     "https://gobennies.com/api/livestats?game_id=")]})),
    # game-card 44: at 5:23 PM it read its school file (gojohnnies.com, SIDEARM's 9435), 75 reads, stats to the score.
    ("SJU vs St. Olaf basketball, Dec 5: a good game", SJU_OLAF, set(),
     dict(rows=DEC_5, teams=TEAMS, now=at("2026-12-05T15:00"),
          listed={SJU_OLAF: [listing(9435, "2026-12-05T23:00:00Z", "mbball", 1115, 1132,
                                     "https://gojohnnies.com/sidearmstats/mbball/summary")]})),
]


def checks():
    """The checks the evals don't reach."""
    flags = lambda rows, **kw: sorted((c, r["id"]) for c, _, r, _ in check(rows, TEAMS, at("2026-12-04T09:00"), **kw))
    two = [game("a", "SJU Hockey vs St. Olaf", "2026-12-10", "7 PM", "SJU Athletics", "Hockey", ["saint-johns", "st-olaf"]),
           game("b", "SJU Hockey vs St. Olaf", "2026-12-10", "7 PM", "SJU Athletic Activities", "Hockey",
                ["st-olaf", "saint-johns"])]
    return night_fixes() + [(flags(two) == [("doubled", "a"), ("doubled", "b"), ("stats", "b")],
             f"one game written twice the same day is doubled, whatever the source: {flags(two)}"),
            (flags([two[0], {**two[1], "sport": "#15 Hockey", "status": "pending"}]) == [],
             "a copy waiting beside its shown game is no Miss: the game shows"),
            (flags([{**two[0], "status": "pending", "start_time": "Noon"}]) == [("start", "a"), ("status", "a")],
             "a game with no shown copy and no clock start is named for both"),
            (flags([game("v", "Sartell Girls Basketball vs Fergus Falls", "2026-12-04", "7:15 PM", "Sartell High School",
                         "Girls Basketball", ["sartell", "fergus-falls"]),
                    game("j", "Girls Basketball vs Fergus Falls · JV", "2026-12-04", "5:45 PM", "Sartell High School",
                         "Girls Basketball · JV", ["sartell", "fergus-falls"])],
                   listed={"v": []}) == [("logo", "j"), ("logo", "j"), ("logo", "v"), ("logo", "v")],
             "a high school's JV and varsity the same day are two games, and get no live checks"),
            ([why for _, _, _, why in check([game("s", "Girls Basketball vs South · 7th Grade", "2026-12-14", "4:15 PM",
                                                   "Sauk Rapids-Rice High School", "Girls Basketball · 7th Grade",
                                                   ["south-junior-high", "sauk-rapids-rice"]),
                                              game("t", "Girls Basketball vs Sauk Rapids · 7th", "2026-12-14", "4:15 PM",
                                                   "South Junior High", "Girls Basketball · 7th Grade",
                                                   ["south-junior-high", "sauk-rapids-rice"], "waiting_logo")],
                                             {**TEAMS, "south-junior-high": {"logo": True}, "sauk-rapids-rice": {"logo": True}},
                                             at("2026-12-12T06:00"))] == [],
             "a high school game waiting beside its shown copy (both schools list it) is no Miss"),
            (flags([two[0]], listed={"a": RuntimeError("HTTP Error 503")}) == [("unread", "a")],
             "SIDEARM's list not read is said, not counted against the game")] + ledger_lines() + sidearm_read()


def night_fixes():
    """The Town data loop's fixes for one game (learning-loops 26), on the evals' real rows."""
    out = []

    def fixed(n, event, reread=None, rows=None):
        case = {**EVALS[n][3], **({"rows": rows} if rows else {})}
        return fixes(event, **case, reread=reread or {})
    sport = fixed(1, EVALS[1][1])
    out.append((sport == [("sport", "its sport reads '#15 Hockey': not followed live",
                           "update public.club_events set sport = 'Hockey' where id = '60d83048-0000-0000-0000-000000000000'"
                           " and sport = '#15 Hockey';")],
                f"a ranking read into the sport: set back to the sport, only while it still reads so: {sport}"))
    two = [game("a1b2c3d4-0", "SJU Hockey vs St. Olaf", "2026-12-10", "7 PM", "SJU Athletic Activities", "Hockey",
                ["st-olaf", "saint-johns"]),
           game("e5f6a7b8-0", "SJU Hockey vs St. Olaf", "2026-12-10", "7 PM", "SJU Athletics", "Hockey",
                ["saint-johns", "st-olaf"])]
    copy = [f for c, _, f in fixed(0, "a1b2c3d4-0", rows=two) if c == "doubled"]
    kept = [f for c, _, f in fixed(0, "e5f6a7b8-0", rows=two) if c == "doubled"]
    out.append((copy == ["update public.club_events set status = 'rejected', review_reason = 'other' where id = "
                         "'a1b2c3d4-0' and status = 'approved'; -- SJU Hockey vs St. Olaf, Thu Dec 10. Kept e5f6a7b8."]
                and kept == [None],
                f"one game twice: the copy taken out, the school's own calendar's kept (live scores follow it): {copy} {kept}"))
    bus = [game("b", "SJU Hockey vs St. Olaf", "2026-12-10", "7 PM", "SJU Athletics", "Hockey", ["saint-johns", "st-olaf"]),
           game("c", "SJU Hockey vs Augsburg", "2026-12-10", "1 PM", "SJU Athletics", "Hockey", ["saint-johns", "augsburg"])]
    out.append(([c for c, _, _ in fixed(0, "b", rows=bus)] == [],
                "two games of one school's sport the same day, other teams, are not doubled: no Miss (spec 24: the same "
                "teams that day)"))
    evil = [{**r, "title": "SJU Hockey\n; drop table public.club_events; --\r\x0bvs St. Olaf "} for r in two]
    sqls = [f for c, _, f in fixed(0, "a1b2c3d4-0", rows=evil) if f]
    out.append((sqls and all(not re.search(r"[\x00-\x1f\x7f\x85  ]", f) for f in sqls)
                and "-- SJU Hockey ; drop table public.club_events; -- vs St. Olaf" in sqls[0],
                f"a scraped title's newline or control char never reaches the SQL (it would end the comment): {sqls}"))
    odd = {**two[0], "sport": "#15 Hockey\n'; drop table x; --", "status": "approved"}
    sqls = [f for c, _, f in fixes(odd["id"], [odd], TEAMS, at("2026-12-04T09:00")) if f]
    out.append((len(sqls) == 1 and all("\n" not in f for f in sqls), f"no scraped value puts a newline in the SQL: {sqls}"))
    late = [f for c, _, f in fixed(3, CSB_OLAF, reread={"csb:21234": "3 PM"},
                                   rows=[{**r, "source_uid": "csb:21234"} for r in DEC_5]) if c == "start"]
    moved = [f for c, _, f in fixed(3, CSB_OLAF, reread={"csb:21234": "1 PM"},
                                    rows=[{**r, "source_uid": "csb:21234"} for r in DEC_5]) if c == "start"]
    out.append((late == [None] and moved == [
        "do $$ begin alter table public.club_events disable trigger club_events_moved; update public.club_events set "
        f"start_time = '1 PM' where id = '{CSB_OLAF}' and start_time = '3 PM'; alter table public.club_events enable "
        "trigger club_events_moved; end $$;"],
        f"a start time is set only when the school's calendar read again and SIDEARM agree on it: {late} {moved}"))
    good = fixed(4, SJU_OLAF)
    out.append((good == [("save", "SIDEARM lists its stats file now",
                          f"select public.save_live_feed('{SJU_OLAF}', 'https://gojohnnies.com/api/livestats?game_id=9435');")],
                f"SIDEARM's list read again with the file in it: saved ahead, no Miss left: {good}"))
    out.append(([(c, f) for c, _, f in fixed(2, CSB_OLAF)] == [("stats", None)]
                and [(c, f) for c, _, f in fixed(0, EVALS[0][1])] == [("logo", None), ("status", None)],
                "no game id yet, a logo (team_logos.py's) and a status: no SQL here"))
    return out


def ledger_lines():
    case = EVALS[0][3]
    got = misses(check(**case) + [("unread", "saint-johns", case["rows"][0], "SIDEARM's list not read: 503")], case["now"])
    want = {"loop": "town_data", "kind": "game", "key": "game|logo|uw-whitewater", "at": "2026-12-12T16:00:00+00:00",
            "event": "22b0456f-0000-0000-0000-000000000000", "why": "uw-whitewater has no logo",
            "quote": "UW-Whitewater Football vs SJU, Sat Dec 12 12 PM: uw-whitewater has no logo"}
    colon = misses(check(**{**case, "rows": [{**case["rows"][0], "title": "Homecoming: UW-Whitewater vs SJU"}]}),
                   case["now"])
    return [(len(got) == 2 and got[0] == want and got[1]["key"] == "game|status|saint-johns",
             f"one ledger line per Miss, key the check and the team, the Event id beside it: {got}"),
            ([m.get("why") for m in colon] == ["uw-whitewater has no logo", "waiting_logo: not in the Town feed, not followed live"],
             f"each line carries its why apart, a title with ': ' or not: {colon}")]


def sidearm_read():
    """sidearm() against SIDEARM's list of 2026-12-12 (trimmed): our school by its id, not New York's St. John's."""
    asked = []

    def get(url):
        asked.append(url)
        return 200, json.dumps({"data": [
            listing(23542, "2026-12-12T18:00:00Z", "football", 1147, 1115, "https://uwwsports.com/sidearmstats/football/summary",
                    "https://uwwsports.com/api/livestats?game_id=23542"),
            listing(15999, "2026-12-12T18:00:00Z", "football", 62, 5, "https://redstormsports.com/sidearmstats/football/")]})
    rows = EVALS[0][3]["rows"] + [game("far", "SJU Football vs Mary Hardin-Baylor", "2026-12-19", "11 AM", "SJU Athletics",
                                       "Football", ["saint-johns", "mary-hardin-baylor"])]
    got = sidearm(rows, date(2026, 12, 12), get)
    return [(list(got) == [rows[0]["id"]] and [x["id"] for x in got[rows[0]["id"]]] == [23542]
             and asked == [f"{SIDEARM_LIST}?livestats=1&start_date=2026-12-12T15:00:00Z&end_date=2026-12-12T21:00:00Z"],
             f"SIDEARM's list is read only 2 days out, around the start, for our school: {got} {asked}")]


def selftest():
    results = []
    caught = flagged = bad = 0
    for name, event, must, case in EVALS:
        got = {c for c, _, r, _ in check(**case) if r["id"] == event}
        if must:
            bad += 1
            caught += must <= got
            results.append((must <= got, f"eval {name}: must flag {sorted(must)}, flagged {sorted(got)}"))
        else:
            flagged += len(got)
            results.append((not got, f"eval {name}: must flag nothing, flagged {sorted(got)}"))
    results += checks()
    for ok, what in results:
        print(("ok   " if ok else "FAIL ") + what)
    passed = sum(ok for ok, _ in results)
    print(f"evals: {caught} of {bad} caught, {flagged} false flags (bar: {bad} of {bad}, 0)")
    print(f"{passed} passed, {len(results) - passed} failed")
    sys.exit(0 if passed == len(results) and caught == bad and flagged == 0 else 1)


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        selftest()
    elif sys.argv[1:2] == ["--event"]:
        event_main(sys.argv[2], sys.argv[sys.argv.index("--reread") + 1] if "--reread" in sys.argv else None)
    else:
        main()
