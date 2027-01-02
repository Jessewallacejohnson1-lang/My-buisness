#!/usr/bin/env python3
"""team_seasons.py: a college team's season, read from its own athletics site, for its team page (BP app
docs/plans/team-pages, ticket 01; Jesse, 2026-12-08: "yes buildall", "college updates live. highschool is tracked
morning after game day").

Saint John's and Saint Ben's sites are SIDEARM's (their athletics departments said yes to reading both, 2026-10-25;
robots.txt asks 30 s between pages, which run.polite_turn keeps). For each team sport the morning reads two pages:

  /sports/<sport>/schedule/<season>  the record (Overall, Conf) and every game played: date, opponent, home or away,
                                     W/L/T and the score
  /sports/<sport>/stats/<season>     each player's season line, from the tables SPORTS names (cells by data-label)

and writes public.team_seasons and public.player_season_stats over the service role. The record between reads is live:
team_season() adds the finals the live-scores function writes after the last game read (team_seasons.live).
A sport is read the morning after a day it played (its games in club_events), and any morning it has no season yet,
so a quiet sport costs nothing. A player hidden at a school's or a parent's ask stays hidden (hidden is never sent),
and a high school one's name is left out of every other team and season too (hidden_kids).

High schools (team-pages 02): each scored sport's record and games from the school's own row on the state league's
schedule, checked against the other school's row or a WJON scoreboard, read the morning after a game day (`live`
false). See the High schools section below. Their player stats (team-pages 03) come from Bound, the league's site,
one page a team (BOUND), each kid as first initial and last name; a player with no stats is kept too, so the page lists
the team until its coach enters some (team-pages 16). Bound fills the stat tabs and the players, and the record and
games only for a season the league's reader hasn't written yet, so the two never take turns.
A meet's place comes from the team's Bound page first (team-pages 08), then WJON, then the league's own section and
state results (team-pages 09; pictures are read on the Mac only, pdf_ocr.swift). A meet sport is read again once a week (each team its own day)
until four weeks after its season, for places entered late.

  python3 sources/scripts/team_seasons.py --selftest
  python3 sources/scripts/team_seasons.py --dry-run [--all] [--high-schools]   read now and print, writing nothing
"""
import argparse, html, json, re, sys
from collections import Counter
from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402  (the polite fetch)

SITES = {"saint-johns": "https://gojohnnies.com", "saint-benedict": "https://gobennies.com"}

# A tab: its name, the stats table's caption, its columns as (the page's label, ours) with ours None for the same, the
# column it sorts by, and its leaders: (column, the Leaders card's word, the unit after the number, a second column).
TABS = {
    "football": [
        ("Passing", "Individual Passing Statistics", ["GP", "CMP", "ATT", "YDS", "TD", "INT"], "YDS",
         [("YDS", "Passing", "yds", "TD")]),
        ("Rushing", "Individual Rushing Statistics", ["GP", "ATT", ("Net", "YDS"), "AVG", "TD"], "YDS",
         [("YDS", "Rushing", "yds", "TD")]),
        ("Receiving", "Individual Receiving Statistics", ["GP", ("NO", "REC"), "YDS", "AVG", "TD"], "YDS",
         [("YDS", "Receiving", "yds", "TD")]),
        ("Defense", "Individual Defensive Statistics", ["GP", "TOT", ("TFL-YDS", "TFL"), ("SCK-YDS", "SACK"), "INT"],
         "TOT", [("TOT", "Tackles", "tackles", None)]),
    ],
    "basketball": [
        ("Averages", "Individual Player Averages",
         ["GP", ("PTS/G", "PTS"), ("REB/G", "REB"), ("AST/G", "AST"), "FG%", "3PT%"], "PTS",
         [("PTS", "Points", "a game", None), ("REB", "Rebounds", "a game", None), ("AST", "Assists", "a game", None)]),
    ],
    "hockey": [
        ("Skaters", "Individual Overall Skaters Statistics", ["GP", "G", "A", "PTS", "+/-", ("PN-PIM", "PIM")], "PTS",
         [("PTS", "Points", "pts", "G")]),
        ("Goalies", "Individual Overall Goaltenders Statistics",
         [("GP-GS", "GP"), "SV", "GA", "SV%", ("AVG", "GAA"), "W"], "SV", [("SV", "Saves", "saves", None)]),
    ],
    "soccer": [
        ("Field", "Individual Overall Offensive Statistics", ["GP", "G", "A", "PTS", "SH", "SOG"], "PTS",
         [("G", "Goals", "goals", "A")]),
        ("Keepers", "Individual Overall Goalkeeping Statistics",
         ["GP", "SV", "GA", "GAA", "SV%", ("SHO/CBO", "SHO")], "SV", [("SV", "Saves", "saves", None)]),
    ],
    "baseball": [
        ("Batting", "Individual Overall Batting Statistics", ["AVG", "AB", "H", "HR", "RBI", "SB"], "H",
         [("H", "Hits", "hits", "HR")]),
        ("Pitching", "Individual Overall Pitching Statistics", ["ERA", ("W-L", "W"), "IP", "SO", "BB", "SV"], "SO",
         [("SO", "Strikeouts", "K", None)]),
    ],
}
TABS["softball"] = TABS["baseball"]

# Each college team the page reads: (team, its activity's name in team_activities, the site's sport, our sport).
# The fall's start: a sport whose season crosses New Year (basketball, hockey) is "2026-27".
TEAMS = [
    ("saint-johns", "Football", "football", "football"),
    ("saint-johns", "Basketball", "mens-basketball", "basketball"),
    ("saint-johns", "Hockey", "mens-ice-hockey", "hockey"),
    ("saint-johns", "Soccer", "mens-soccer", "soccer"),
    ("saint-johns", "Baseball", "baseball", "baseball"),
    ("saint-benedict", "Basketball", "womens-basketball", "basketball"),
    ("saint-benedict", "Hockey", "womens-ice-hockey", "hockey"),
    ("saint-benedict", "Soccer", "womens-soccer", "soccer"),
    ("saint-benedict", "Softball", "softball", "softball"),
]
# High schools (team-pages 03): their coaches post each season on Bound, the league's site, and the schools said yes
# (Jesse, 2026-12-08). One page a team holds the record, every game and every player's line in its page data:
# /mn/schools/<school>/<sport>/v/stats/<school year>. Bound's robots.txt allows it with a 10 s Crawl-delay
# (run.polite_turn keeps it); it refuses our plain user agent, so the morning's crawler name goes instead.
# Seasons before this school year need a sign-in, so a spring sport waits for its spring.
BOUND = "https://www.gobound.com/mn/schools"
BOUND_UA = "Mozilla/5.0 (compatible; BlockPartyBot/1.0; +https://blockpartystjoe.com)"
HS_SCHOOLS = {"apollo": "stcloudapollo", "tech": "stcloudtech", "cathedral": "stcloudcathedral",
              "sartell": "sartellhs", "sauk-rapids-rice": "saukrapidsrice", "rocori": "rocori"}
# Each sport: Bound's slug, our sport, how club_events names its varsity games, and the names the schools'
# team_activities use for it.
HS_SPORTS = [
    ("fb", "football", ["Football"], ["Football"]),
    ("boysbasketball", "basketball", ["Boys Basketball"], ["Boys Basketball", "Basketball - Boys"]),
    ("girlsbasketball", "basketball", ["Girls Basketball"], ["Girls Basketball", "Basketball - Girls"]),
    ("bhk", "hockey", ["Boys Hockey"], ["Boys Hockey", "Hockey - Boys"]),
    ("girlshockey", "hockey", ["Girls Hockey"], ["Girls Hockey", "Hockey - Girls"]),
    ("boyssoccer", "soccer", ["Boys Soccer", "Soccer"], ["Boys Soccer", "Soccer - Boys", "Soccer (boys)"]),
    ("girlssoccer", "soccer", ["Girls Soccer"], ["Girls Soccer", "Soccer - Girls", "Soccer (girls)"]),
    ("baseball", "baseball", ["Baseball"], ["Baseball"]),
    ("softball", "softball", ["Softball"], ["Softball", "Softball (Fastpitch)"]),
    ("gvb", "volleyball", ["Volleyball"], ["Volleyball (girls)"]),
]
# As TABS, with Bound's group title for the caption; a column (Bound's, ours, i) keeps the i-th of "96/165".
BOUND_TABS = {
    "football": [
        ("Passing", "Passing", [("C/ATT", "CMP", 0), ("C/ATT", "ATT", 1), "YDS", ("TDS", "TD"), "INT"], "YDS",
         [("YDS", "Passing", "yds", "TD")]),
        ("Rushing", "Rushing", [("CAR", "ATT"), "YDS", ("YPC", "AVG"), ("TDS", "TD")], "YDS",
         [("YDS", "Rushing", "yds", "TD")]),
        ("Receiving", "Receiving", ["REC", "YDS", ("YPC", "AVG"), ("TDS", "TD")], "YDS",
         [("YDS", "Receiving", "yds", "TD")]),
        ("Defense", "Defense", ["TOT", "SOLO", "TFL", ("SACKS", "SACK")], "TOT", [("TOT", "Tackles", "tackles", None)]),
    ],
    "basketball": [
        ("Players", "Player Stats", ["GP", "PTS", ("RBD", "REB"), "AST", "STL", ("FGPCT", "FG%"), ("3PPCT", "3PT%")],
         "PTS", [("PTS", "Points", "pts", None), ("REB", "Rebounds", "reb", None), ("AST", "Assists", "ast", None)]),
    ],
    "hockey": [
        ("Skaters", "Box Score", ["GP", "G", ("AST", "A"), "PTS", "+/-", "PIM"], "PTS", [("PTS", "Points", "pts", "G")]),
        ("Goalies", "Goalkeeping", ["MIN", "SV", "GA", ("PCT", "SV%")], "SV", [("SV", "Saves", "saves", None)]),
    ],
    "soccer": [
        ("Field", "Box Score", ["GP", "G", ("AST", "A"), "PTS", ("SHT", "SH"), "SOG"], "PTS",
         [("G", "Goals", "goals", "A")]),
        ("Keepers", "Goalkeeping", ["MIN", "SV", "GA", ("PCT", "SV%")], "SV", [("SV", "Saves", "saves", None)]),
    ],
    "baseball": [
        ("Batting", "Hitting", ["AVG", "AB", "H", "HR", "RBI", "R"], "H", [("H", "Hits", "hits", "HR")]),
        ("Pitching", "Pitching", ["ERA", ("REC", "W", 0), "IP", "SO", "BB", "SV"], "SO",
         [("SO", "Strikeouts", "K", None)]),
    ],
}
BOUND_TABS["softball"] = BOUND_TABS["baseball"]
BOUND_TABS["volleyball"] = [
    ("Offense", "Offense", ["SP", ("KLS", "K"), ("ERR", "E"), ("ATT", "TA"), ("EFF", "PCT"), "AST"], "K",
     [("K", "Kills", "kills", None), ("AST", "Assists", "ast", None)]),
    ("Defense", "Defense", ["SP", "DIG", ("SOLO", "BS"), ("AST", "BA"), "BLK"], "DIG",
     [("DIG", "Digs", "digs", None), ("BLK", "Blocks", "blk", None)]),
    ("Serving", "Serving", ["SP", "ACE", ("ATT", "TA"), ("EFF", "PCT")], "ACE", [("ACE", "Aces", "aces", None)]),
]
# A "made-and-more" cell keeps one count: tackles for loss before their yards, minutes after the penalties.
FIRST = {"TFL-YDS", "SCK-YDS", "GP-GS", "W-L", "SB"}
LAST = {"PN-PIM"}
WINTER = {"basketball", "hockey"}
SPRING = {"baseball", "softball"}
MONTHS = {m: i for i, m in enumerate(["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov",
                                      "dec"], 1)}


def season(sport, today):
    """The season a sport is in, or last played, on `today`, as SIDEARM names it."""
    y = today.year
    if sport in WINTER:
        start = y if today.month >= 8 else y - 1
        return f"{start}-{str(start + 1)[2:]}"
    if sport in SPRING:
        return str(y if today.month >= 2 else y - 1)
    return str(y if today.month >= 8 else y - 1)


def text(s):
    return " ".join(html.unescape(re.sub(r"<[^>]+>", " ", s)).split())


def person(name):
    """SIDEARM's "Melvin Jr., Sedric" as "Sedric Melvin Jr."."""
    last, _, first = name.partition(",")
    return f"{first.strip()} {last.strip()}".strip() if first else name.strip()


def record(words):
    """"17-3-3" as (17, 3, 3); None for anything else."""
    m = re.fullmatch(r"(\d+)-(\d+)(?:-(\d+))?", words.strip())
    return (int(m[1]), int(m[2]), int(m[3] or 0)) if m else None


def schedule(page, season_name):
    """The schedule page's record and games played: {overall, conf, conf_name, games}."""
    pairs = dict(re.findall(r'<span class="flex-item-1">([^<]*)</span>\s*<span class="flex-item-1">([^<]*)</span>',
                            page))
    conf_name = re.search(r'"Conference":"([^"]+)"', page)
    games = []
    start = int(season_name[:4])
    for block in re.split(r'(?=<li class="sidearm-schedule-game )', page)[1:]:
        head = block[:block.find(">")]
        if "sidearm-schedule-game-completed" not in head:
            continue
        when = re.search(r'sidearm-schedule-game-opponent-date[^>]*>\s*<span>\s*([A-Za-z]{3})\w*\.? (\d{1,2})', block)
        res = re.search(r'sidearm-schedule-game-result[^>]*>(.*?)</div>', block, re.S)
        name = re.search(r'sidearm-schedule-game-opponent-name[^>]*>(.*?)</div>', block, re.S)
        if not (when and res and name):
            continue
        words = text(res[1])
        m = re.search(r"\b([WLT])\b,?\s*(\d+)-(\d+)", words)
        if not m:
            continue
        month = MONTHS[when[1].lower()]
        year = start + 1 if len(season_name) > 4 and month < 8 else start
        hi, lo = max(int(m[2]), int(m[3])), min(int(m[2]), int(m[3]))
        us, them = (hi, lo) if m[1] == "W" else (lo, hi) if m[1] == "L" else (hi, lo)
        # "#15 DePauw (NCAA Third Round)": the rank goes, the round is kept apart.
        opp = re.match(r"(?:#\d+\s+)?(.*?)\s*(?:\((.*)\))?$", text(name[1]))
        games.append({"date": f"{year}-{month:02d}-{int(when[2]):02d}", "opponent": opp[1], "round": opp[2],
                      "home": "sidearm-schedule-home-game" in head, "us": us, "them": them})
    return {"overall": record(pairs.get("Overall", "")), "conf": record(pairs.get("Conf", "")),
            "conf_name": conf_name[1] if conf_name else None, "games": sorted(games, key=lambda g: g["date"])}


def stats(page, tabs):
    """Each player's lines by tab: {name: {"uni", "stats": {tab: {col: "value"}}}}, read by each cell's data-label."""
    players = {}
    for tab, caption, cols, _, _ in tabs:
        m = re.search(r"<caption[^>]*>\s*" + re.escape(caption) + r"\s*</caption>(.*?)</table>", page, re.S)
        if not m:
            continue
        for row in re.findall(r"<tr[^>]*>(.*?)</tr>", m[1], re.S):
            who = re.search(r'<a [^>]*data-player-id="\d+"[^>]*>([^<]+)</a>', row)
            if not who:
                continue  # Total, Team and Opponents rows have no player
            name = person(html.unescape(who[1]))
            uni = (re.search(r'mobile-jersey-number">\s*(\d{1,3})\s*<', row)
                   or re.search(r'^\s*<td class="hide-on-medium-down[^"]*"[^>]*>\s*(\d{1,3})\s*</td>', row))
            cells = {lab: text(v) for lab, v in re.findall(r'data-label="([^"]*)"[^>]*>(.*?)</td>', row, re.S)}
            line = {}
            for c in cols:
                theirs, ours = c if isinstance(c, tuple) else (c, c)
                v = cells.get(theirs)
                if v is not None:
                    line[ours] = (v.split("-")[0] if theirs in FIRST else v.split("-")[-1] if theirs in LAST
                                  else v)
            p = players.setdefault(name, {"uni": uni[1] if uni else None, "stats": {}})
            p["stats"][tab] = line
    return players


def tab_rows(tabs):
    return [{"name": t, "cols": [c[1] if isinstance(c, tuple) else c for c in cols], "sort": sort,
             "leaders": [{"col": col, "label": label, "unit": unit, "also": also} for col, label, unit, also in leads]}
            for t, _, cols, sort, leads in tabs]


def team_id(opponent, teams):
    """Our team for an opponent's name ("Hamline University" is hamline), for its logo; None when we have none."""
    key = lambda s: re.sub(r"\b(university|college|of)\b|[^a-z0-9]", "", (s or "").lower())
    k = key(opponent)
    for t in teams:
        if k and k in {key(t["name"]), key(t.get("short_name")), *map(key, t.get("aliases") or [])}:
            return t["id"]
    return None


def due(db, today, team, activity_id, sports=None):
    """Read when it has no season yet, or played yesterday or the day before (a late final). `sports`: a high
    school's games of this sport only, as club_events names them ("Boys Basketball"), not its JV's or other sports'."""
    have = db.rest("GET", f"team_seasons?select=season&activity_id=eq.{activity_id}&limit=1")
    if not have:
        return True
    ids = quote("{" + team + "}", safe="")
    since = (today - timedelta(days=2)).isoformat()
    only = "&sport=in.(" + ",".join(quote(f'"{s}"', safe="") for s in sports) + ")" if sports else ""
    played = db.rest("GET", f"club_events?select=id,sport,title&team_ids=cs.{ids}&event_date=gte.{since}"
                            f"&event_date=lt.{today.isoformat()}&status=eq.approved{only}")
    return bool(played)


def read_team(team, activity, slug, sport, today, teams, fetch=run.fetch):
    """One team's season and players as rows for the two tables."""
    site, name = SITES[team], season(sport, today)
    sched_url, stats_url = f"{site}/sports/{slug}/schedule/{name}", f"{site}/sports/{slug}/stats/{name}"
    sched = schedule(fetch(sched_url)[1], name)
    players = stats(fetch(stats_url)[1], TABS[sport])
    w, l, t = sched["overall"] or (0, 0, 0)
    cw, cl, ct = sched["conf"] or (None, None, None)
    games = [{**g, "team_id": team_id(g["opponent"], teams)} for g in sched["games"]]
    if not sched["overall"] and not games and not players:
        return None, []
    season_row = {"team_id": team, "activity_id": activity, "season": name, "wins": w, "losses": l, "ties": t,
                  "conf_name": sched["conf_name"] if sched["conf"] else None, "conf_wins": cw, "conf_losses": cl,
                  "conf_ties": ct, "games": games, "tabs": tab_rows(TABS[sport]), "live": True, "source_url": sched_url,
                  "read_at": today.isoformat() + "T12:00:00Z"}
    rows = [{"team_id": team, "activity_id": activity, "season": name, "uni": p["uni"], "name": n, "pkey": n,
             "stats": p["stats"], "source_url": stats_url} for n, p in players.items()]
    return season_row, rows


def school_year(sport, season_name):
    """Bound's school year for one of our seasons: football "2026" and hockey "2026-27" are "2026-27", baseball
    "2027" is "2026-27"."""
    if len(season_name) > 4:
        return season_name
    y = int(season_name) - (1 if sport in SPRING else 0)
    return f"{y}-{str(y + 1)[2:]}"


def page_data(page):
    """A Bound page's data: Nuxt's __NUXT_DATA__, a list where each value points at others by index."""
    m = re.search(r'<script[^>]*id="__NUXT_DATA__"[^>]*>(.*?)</script>', page, re.S)
    if not m:
        raise ValueError("no page data")
    d, memo = json.loads(m[1]), {}
    wraps = {"Reactive", "ShallowReactive", "Ref", "ShallowRef", "EmptyRef", "Set", "Map", "Date", "NuxtError"}

    def at(i):
        if i in memo:
            return memo[i]
        v = d[i]
        if isinstance(v, list) and v and isinstance(v[0], str) and v[0] in wraps:
            memo[i] = at(v[1]) if len(v) > 1 and type(v[1]) is int else None
        elif isinstance(v, list):
            memo[i] = out = []
            out.extend(at(x) if type(x) is int else x for x in v)
        elif isinstance(v, dict):
            memo[i] = out = {}
            out.update({k: at(x) if type(x) is int else x for k, x in v.items()})
        else:
            memo[i] = v
        return memo[i]
    return at(0)["data"]


def short_name(first, last):
    """High school players as first initial and last name (Jesse's yes, team-pages 01 question 2)."""
    first, last = (first or "").strip(), (last or "").strip()
    if len(last) > 1 and last.isupper():  # some coaches type in capitals: ROCORI's hockey list, all 38 (2027-01-01)
        last = re.sub(r"\bMc([a-z])", lambda m: "Mc" + m[1].upper(), last.title())
    return f"{first[:1].upper()}. {last}" if first and last else last or first


def bound_team(page, tabs):
    """A Bound stats page as (record, games, players) for its team, players by Bound's athlete id:
    {"name", "uni", "pos", "stats"}. A player on the team's list with no line yet has empty stats (team-pages 16)."""
    data = page_data(page)
    team = next(v for k, v in data.items() if k.startswith("GET /api/teams/slug/"))
    us = team["IDTeam"]
    games = []
    for c in (team.get("CompDictionary") or {}).values():
        sides = list((c.get("TeamDictionary") or {}).values())
        mine = [s for s in sides if s["IDTeam"] == us]
        if not (c.get("FinalFlag") and c.get("HeadToHeadFlag") and c.get("Status") == "active") or \
                c.get("ExhibitionFlag") or len(sides) != 2 or not mine:
            continue
        them = next(s for s in sides if s is not mine[0])
        when = datetime.fromisoformat(c["StartDateTime"].replace("Z", "+00:00")).astimezone(ZoneInfo(c.get(
            "Timezone") or "America/Chicago"))
        games.append({"date": when.date().isoformat(), "opponent": them["Name"], "round": None,
                      "home": bool(mine[0].get("HomeFlag")), "us": mine[0]["Score"], "them": them["Score"]})
    people = team.get("AthleteDictionary") or {}
    groups = {g["Title"]: g for k, v in data.items() if k.startswith("POST /api/teams/") and "/stats" in k
              for g in v}
    players = {}
    for tab, title, cols, _, _ in tabs:
        g = groups.get(title)
        if not g:
            continue
        abbr = {h["MetricId"]: h["Abbr"] for h in g["HeaderItems"]}
        for row in g["Rows"]:
            a = row.get("AthleteData") or {}
            p = people.get(row.get("AthleteId")) or {}
            if row.get("CompetitorType") != "athlete":
                continue
            first, last = p.get("FirstName"), p.get("LastName")
            if not last:
                first, _, last = (a.get("FullName") or "").partition(" ")
            cells = {abbr.get(m["MetricId"]): str(m.get("ValueDisplay", "")) for m in row.get("MetricItems") or []}
            line = {}
            for c in cols:
                theirs, ours, part = (c, c, None) if isinstance(c, str) else (*c, None)[:3]
                v = cells.get(theirs)
                if v is not None:
                    line[ours] = re.split(r"[/-]", v)[part] if part is not None and re.search(r"[/-]", v[1:]) else v
            if not line:  # an empty row is no stats: she is listed with the team below, by its rules
                continue
            uni = a.get("JerseyNumberHome") or p.get("JerseyNumberHome")
            # Keyed by Bound's athlete id: two sisters are both "S. Bauer", the number tells them apart (team-pages 06).
            pl = players.setdefault(str(row["AthleteId"]), {
                "name": short_name(first, last), "uni": uni if re.fullmatch(r"\d{1,3}", uni or "") else None,
                "pos": a.get("PositionDisplay") or None, "stats": {}})
            pl["stats"][tab] = line
    for key, p in people.items():
        # Who is on the team, until its coach enters stats (team-pages 16). Half a name can't be shortened: left out,
        # and so is a child listed under 7th grade, where varsity starts (Tech's soccer page had three, 2027-01-01).
        if p.get("Active") and str(key) not in players and (p.get("FirstName") or "").strip() \
                and (p.get("LastName") or "").strip() and not re.fullmatch("0?[1-6]", p.get("YearInSchool") or ""):
            uni = p.get("JerseyNumberHome")
            players[str(key)] = {
                "name": short_name(p["FirstName"], p["LastName"]),
                "uni": uni if re.fullmatch(r"\d{1,3}", uni or "") else None,
                "pos": "/".join(x for x in (p.get("Position1"), p.get("Position2")) if x) or None, "stats": {}}
    return (team.get("Wins", 0), team.get("Losses", 0), team.get("Ties", 0)), sorted(games, key=lambda g: g["date"]), \
        players


# A meet sport's Bound page, by our (sport, gender): its coaches enter each meet's team places there (team-pages 08).
BOUND_MEETS = {("swim", "girls"): "gsw", ("swim", "boys"): "bsw", ("cross country", "girls"): "girlscrosscountry",
               ("cross country", "boys"): "boyscrosscountry", ("track", "girls"): "girlstrack",
               ("track", "boys"): "boystrack", ("nordic skiing", "girls"): "girlsnordicski",
               ("nordic skiing", "boys"): "boysnordicski", ("alpine skiing", "girls"): "girlsaplineskiing",
               ("alpine skiing", "boys"): "boysaplineskiing", ("golf", "girls"): "ggf", ("golf", "boys"): "bgs",
               ("gymnastics", None): "ggy", ("gymnastics", "girls"): "ggy"}


def bound_meets(page):
    """A Bound team page's meets of many teams that the team placed in, oldest first: {date, name, place, of, score},
    "of" the teams with a team score (a team short of runners has none), the date the meet's first day."""
    data = page_data(page)
    team = next(v for k, v in data.items() if k.startswith("GET /api/teams/slug/"))
    out = []
    for c in (team.get("CompDictionary") or {}).values():
        sides = list((c.get("TeamDictionary") or {}).values())
        mine = [x for x in sides if x["IDTeam"] == team["IDTeam"]]
        if (c.get("HeadToHeadFlag") or c.get("ExhibitionFlag") or c.get("Status") != "active" or not c.get("FinalFlag")
                or not mine or not mine[0].get("Place")):
            continue
        when = datetime.fromisoformat(c["StartDateTime"].replace("Z", "+00:00")).astimezone(ZoneInfo(c.get(
            "Timezone") or "America/Chicago"))
        out.append({"date": when.date().isoformat(), "name": " ".join((c.get("Title") or "").split()),
                    "place": mine[0]["Place"], "of": sum(1 for x in sides if x.get("Place")),
                    "score": str(num(str(mine[0].get("Score")))) if mine[0].get("Score") else None})
    return sorted(out, key=lambda m: m["date"])


def with_bound(meets, duals, bound):
    """The league's meets with Bound's places laid over them: a Bound meet that began up to two days before a league
    meet's day is that meet (one only; two the same days are left to WJON). Bound's meets the league leaves out (a
    state meet) join, named, unless a dual is on that day (the league's dual is the one shown). Returns the meets and
    the ones Bound and WJON give two places for (Bound's stays)."""
    out, used, clash = [], set(), []
    for g in meets:
        day = date.fromisoformat(g["date"])
        hits = [i for i, b in enumerate(bound)
                if i not in used and day - timedelta(2) <= date.fromisoformat(b["date"]) <= day]
        if len(hits) == 1:
            b = bound[hits[0]]
            used.add(hits[0])
            if g.get("place") is not None and g["place"] != b["place"] and g.get("check") == "wjon":
                clash.append(g)
            g = g | {"place": b["place"], "of": b["of"], "score": b["score"], "check": "bound"}
        out.append(g)
    taken = {g["date"] for g in out} | {g["date"] for g in duals}
    for i, b in enumerate(bound):
        if i not in used and b["name"] and b["date"] not in taken:
            out.append({"kind": "meet", "date": b["date"], "name": b["name"], "round": meet_round(b["name"]),
                        "place": b["place"], "of": b["of"], "score": b["score"], "check": "bound"})
    return sorted(out, key=lambda g: g["date"]), clash


# The league's own results (team-pages 09): each sport's state meet results page and its section meets' listing link
# results PDFs. Hy-Tek's (swim) carry text and read anywhere; others are pictures (cross country's state results, the
# 6A section swim meet's), which Apple's Vision reads on the Mac only (pdf_ocr.swift). A place read on the Mac is
# kept by the cloud's mornings after it (check "mshsl"). Bound and WJON come first: the league fills what they leave.
OCR = Path(__file__).resolve().parent / "pdf_ocr.swift"
PDF_MAX = 12_000_000
NOT_RESULTS = re.compile(r"prelim|psych|heat|sheet|program|lane|diving|map|guide|schedule", re.I)
MEET_NAMES = {"swim": "Swim & Dive", "cross country": "Cross Country", "track": "Track and Field",
              "alpine skiing": "Alpine Skiing", "nordic skiing": "Nordic Skiing", "golf": "Golf",
              "gymnastics": "Gymnastics"}


def get_pdf(url):
    """A PDF's bytes through the polite fetch's turn (run.fetch decodes text and stops at 2 MB). mshsl.org's
    robots.txt bars every PDF; Jesse read its results PDFs anyway ("do it anyways", 2026-12-09): a handful a
    season, one at a time, Crawl-delay kept. Any other site's robots.txt still holds."""
    import urllib.request
    with run.polite_turn(url, owner_allows=url.startswith(LEAGUE + "/sites/default/files/")):
        with run._open(urllib.request.Request(url, headers={"User-Agent": run.UA}), 60) as r:
            return r.read(PDF_MAX)


def pdf_text(data, ocr=None):
    """A results PDF's lines: Hy-Tek's text layer, its team rankings as "1. Visitation | 253"; else Vision's read on
    a Mac (whole pages, then tiles); None for a picture where no Mac reads it."""
    import zlib
    parts = []
    for m in re.finditer(rb"stream\r?\n(.*?)endstream", data, re.S):
        try:
            s = zlib.decompress(m[1])
        except zlib.error:
            continue
        for arr, one in re.findall(rb"\[(.*?)\]\s*TJ|\(((?:[^()\\]|\\.)*)\)\s*Tj", s, re.S):
            parts.append((b"".join(re.findall(rb"\(((?:[^()\\]|\\.)*)\)", arr)) if arr else one).decode("latin1"))
    if parts:
        t = "|".join(parts)
        head = "\n".join(t.split("|")[:12])
        # a team's name comes in pieces ("Sauk |Rapids-Rice"): every piece between its rank and its score
        ranks = [f"{n}. {''.join(name.split('|'))} | {score}" for n, name, score in re.findall(
            r"\|(\d{1,2})\.\|((?:[^|\d][^|]*\|)+?)(\d{1,4}(?:\.\d+)?)(?=\|)", "|" + t[t.rfind("Team Rankings"):] + "|")]
        return head + "\nTeam Rankings\n" + "\n".join(ranks) if "Team Rankings" in t else head
    if ocr is None:
        import shutil
        if not (sys.platform == "darwin" and shutil.which("swift")):
            return None
        ocr = mac_ocr
    return ocr(data)


def mac_ocr(data):
    import subprocess, tempfile
    with tempfile.NamedTemporaryFile(suffix=".pdf") as f:
        f.write(data)
        f.flush()
        return subprocess.run(["swift", str(OCR), f.name], capture_output=True, timeout=600,
                              check=True).stdout.decode()


RANK = re.compile(r"^(\d{1,2})\.?\s+([A-Za-z][A-Za-z.'&/ -]*?)\s*(?:\|\s*(\d{1,4}(?:\.\d+)?)\b|\||$)")


def standings(text):
    """The longest run of team places in a results text: it starts at 1 within two lines of a team heading ("Team
    Rankings", "TEAM SCORING SUMMARY", "Final Standings"), each place the last's or one more (a tie, or after one):
    [(place, name, score or None)]. An athletes' list ("1 Evie Malec | SR") has no team heading over it.
    ponytail: one column only; a field over one column's worth (Class AAA cross country's cont'd) is cut short."""
    best, run_, since = [], [], 99
    for line in text.splitlines():
        m = RANK.match(line.strip())
        n = int(m[1]) if m else None
        if run_ and n in (run_[-1][0], run_[-1][0] + 1, len(run_) + 1):
            run_.append((n, m[2].strip(), m[3]))
            continue
        best = max(best, run_, key=len)
        run_ = [(1, m[2].strip(), m[3])] if n == 1 and since <= 2 else []
        since = 0 if re.search(r"team|standings|rankings", line, re.I) else since + 1
    return max(best, run_, key=len)


def meet_days(text):
    """A results text's meet days (first, last): "11/12/2026 to 11/14/2026", else "Saturday, November 7, 2026"."""
    m = re.search(r"(\d{1,2}/\d{1,2}/\d{4})\s*to\s*(\d{1,2}/\d{1,2}/\d{4})", text)
    if m:
        return tuple(datetime.strptime(x, "%m/%d/%Y").date() for x in m.groups())
    m = re.search(r"(January|February|March|April|May|June|July|August|September|October|November|December) "
                  r"(\d{1,2}), (\d{4})", text)
    if m:
        d = datetime.strptime(" ".join(m.groups()), "%B %d %Y").date()
        return d, d
    return None


def is_us(name, league_name, coops=frozenset()):
    """A standings name is the school's: "Sartell St Stephen", "Rocori Swim & Dive", a name cut short ("St. Cloud
    Cathedra", 14 letters at least), or its co-op's."""
    them, us = name_key(name), name_key(league_name)
    return them.startswith(us) or len(them) >= 14 and us.startswith(them) or them in coops


class League:
    """The league's results pages for one morning, each page and PDF read once for every school."""

    def __init__(self, fetch, pdf=get_pdf, ocr=None):
        self.fetch, self.pdf, self.ocr, self.pages, self.texts, self.pictures = fetch, pdf, ocr, {}, {}, []

    def page(self, url):
        if url not in self.pages:
            self.pages[url] = self.fetch(url)[1]
        return self.pages[url]

    def text(self, url):
        if url not in self.texts:
            self.texts[url] = pdf_text(self.pdf(url), self.ocr)
            if self.texts[url] is None:
                self.pictures.append(url)
        return self.texts[url]

    def results(self, act, act_name, gender, years, sections):
        """[(round, url)] of the sport's results PDFs: the state results page's (the gender's or both) and, for each
        (section, class) like (6, "A"), that section meet's."""
        out = []
        index = self.page(f"{LEAGUE}/sports-and-activities")
        slug = next((h for h, t in re.findall(r'href="(/sports-and-activities/[^"]+)"[^>]*>(.*?)</a>', index, re.S)
                     if same_sport(act_name, html.unescape(re.sub(r"<[^>]+>", "", t)))), None)
        if not slug:
            return out
        sport = self.page(LEAGUE + slug)
        for href in dict.fromkeys(re.findall(r'href="(/(\d{4})-[^"]*state[^"]*)"', sport)):
            if href[1] in years and re.search(r"result", href[0]):
                for pdf in dict.fromkeys(re.findall(r'href="([^"]+\.pdf)"', self.page(LEAGUE + href[0]))):
                    # the file's gender, else its page's ("/2026-girls-swim-state-meet-results...")
                    words = (gender_says(pdf.rsplit("/", 1)[-1].replace("-", " "))
                             or gender_says(href[0].replace("-", " ")))
                    if not NOT_RESULTS.search(pdf.rsplit("/", 1)[-1]) and (not words or gender in words):
                        out.append(("State", pdf if pdf.startswith("http") else LEAGUE + pdf))
        if sections:
            listing = self.page(f"{LEAGUE}/section-events")
            opts = lambda name: {html.unescape(t).strip(): v for v, t in re.findall(
                r'<option value="(\d+)"[^>]*>([^<]*)', listing[listing.find(f'name="{name}"'):].split("</select>")[0])}
            year_ids = {k: v for k, v in opts("field_year_target_id").items() if k[:4] in years}
            for (sec, cls) in sections:
                for y in year_ids.values():
                    page = self.page(f"{LEAGUE}/section-events?field_activity_target_id={act}"
                                     f"&field_year_target_id={y}&field_section_target_id="
                                     f"{opts('field_section_target_id').get(str(sec), '')}"
                                     f"&field_class_target_id={opts('field_class_target_id').get(cls, '')}")
                    for pdf in dict.fromkeys(re.findall(r'href="([^"]+\.pdf)"', page[page.find("<main"):])):
                        out.append(("Section", pdf if pdf.startswith("http") else LEAGUE + pdf))
        return out


def league_places(results, texts, league_name, coops, sport, start="0000", end="9999"):
    """The school's places from the league's results held in its season (`start`..`end`; the boys' swim page links
    the girls' fall results): [{date, first, name, round, place, of, score}]."""
    out = []
    for rnd, url in results:
        text = texts(url)
        days = text and meet_days(text)
        if not days or not start <= days[1].isoformat() <= end:
            continue
        rows = standings(text)
        mine = [r for r in rows if is_us(r[1], league_name, coops)]
        if len(mine) == 1:
            place, _, score = mine[0]
            out.append({"date": days[1].isoformat(), "first": days[0].isoformat(), "round": rnd,
                        "name": f"MSHSL {rnd} {MEET_NAMES[sport]} Meet", "place": place, "of": len(rows),
                        "score": score and str(num(score))})
    return out


def with_league(meets, duals, places):
    """The league's places laid under the meets: each fills the same round's meet within its days (a day either
    side) that has no place yet, or joins as its own meet when there is none and no dual that day. Returns the
    meets and the ones whose place differs (theirs stays)."""
    out, clash = [dict(g) for g in meets], []
    for p in places:
        lo, hi = date.fromisoformat(p["first"]) - timedelta(1), date.fromisoformat(p["date"]) + timedelta(1)
        # the last of the round's meets in those days: the finals, not a prelim or a diving day before them
        hit = next((g for g in reversed(out) if g.get("round") == p["round"]
                    and lo <= date.fromisoformat(g["date"]) <= hi), None)
        if hit is None:
            if p["date"] not in {g["date"] for g in duals}:
                out.append({"kind": "meet", "date": p["date"], "name": p["name"], "round": p["round"],
                            "place": p["place"], "of": p["of"], "score": p["score"], "check": "mshsl"})
        elif hit.get("place") is None or hit.get("check") == "mshsl":
            hit.update(place=p["place"], of=p["of"], score=p["score"], check="mshsl")
        elif hit["place"] != p["place"]:
            clash.append(hit)
    return sorted(out, key=lambda g: g["date"]), clash


def read_bound(team, activity, school, slug, sport, today, teams, fetch=run.fetch):
    """One high school team's season and players as rows for the two tables; (None, []) out of its season."""
    name = season(sport, today)
    year = school_year(sport, name)
    if year != school_year("football", season("football", today)):
        return None, []  # last spring's season needs a sign-in; this sport's next one hasn't started
    url = f"{BOUND}/{school}/{slug}/v/stats/{year}"
    (w, l, t), games, players = bound_team(fetch(url, headers={"User-Agent": BOUND_UA})[1], BOUND_TABS[sport])
    if not games and not any(p["stats"] for p in players.values()) and not (w or l or t):
        return None, []  # a list of players alone is a season that hasn't started
    games = [{**g, "team_id": team_id(g["opponent"], teams)} for g in games]
    season_row = {"team_id": team, "activity_id": activity, "season": name, "wins": w, "losses": l, "ties": t,
                  "conf_name": None, "conf_wins": None, "conf_losses": None, "conf_ties": None, "games": games,
                  "tabs": tab_rows(BOUND_TABS[sport]), "live": False, "source_url": url,
                  "read_at": today.isoformat() + "T12:00:00Z"}
    rows = [{"team_id": team, "activity_id": activity, "season": name, "uni": p["uni"], "pos": p["pos"],
             "name": p["name"], "pkey": k, "stats": p["stats"], "source_url": url} for k, p in players.items()]
    return season_row, rows


def keep(run_, dry_run=False):
    """The morning's step: each due team read and written, one line each; anything that breaks is one line."""
    try:
        done = run_.part(f"team-seasons{'-dry-run' if dry_run else ''}.json")
        if done.saved is not None:
            return done.saved
        lines = kept_lines(run_.db, run_.today, dry_run) + hs_lines(run_.db, run_.today, dry_run)
        done.save(lines)
        return lines
    except Exception as e:
        return [f"[morning] team seasons failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(db, today, dry_run, every=False):
    teams = db.rest("GET", "teams?select=id,name,short_name,aliases")
    acts = {(a["team_id"], a["name"]): a["id"] for a in db.rest(
        "GET", "team_activities?select=id,team_id,name&team_id=in.(" + ",".join(["saint-johns", "saint-benedict",
                                                                                *HS_SCHOOLS]) + ")")}
    jobs = [(team, act_name, None, lambda a, t=team, s=slug, sp=sport: read_team(t, a, s, sp, today, teams))
            for team, act_name, slug, sport in TEAMS]
    for team, school in HS_SCHOOLS.items():
        for slug, sport, played, names in HS_SPORTS:
            act_name = next((n for n in names if (team, n) in acts), None)
            if act_name:
                jobs.append((team, act_name, played, lambda a, t=team, sc=school, s=slug, sp=sport:
                             read_bound(t, a, sc, s, sp, today, teams)))
    lines, hidden = [], hidden_kids(db, dry_run)
    # "DEWITT" on one list is "DeWitt" on the player's other team's: the spelling with the inner capital wins.
    inner = {p["name"].lower(): p["name"] for p in db.rest(
        "GET", f"player_season_stats?select=name&team_id=in.({','.join(HS_SCHOOLS)})&name=match.%5Ba-z%5D%5BA-Z%5D") or []}
    for team, act_name, played, read in jobs:
        activity = acts.get((team, act_name))
        what = f"{team} {act_name}"
        if not activity or not (every or due(db, today, team, activity, played)):
            continue
        try:
            season_row, rows = read(activity)
        except Exception as e:
            lines.append(f"- Team season for {what} not read: {' '.join(str(e).split())[:160]}")
            continue
        if not season_row:
            if played is None:  # a high school sport out of season or not on Bound says nothing
                lines.append(f"- Team season for {what}: nothing on its pages yet")
            continue
        if played is not None:
            inner.update({p["name"].lower(): p["name"] for p in rows if re.search("[a-z][A-Z]", p["name"])})
            rows = [{**p, "name": inner.get(p["name"].lower(), p["name"])} for p in rows
                    if p["name"].lower() not in hidden]
        if rows and not any(p["stats"] for p in rows) and db.rest(
                "GET", f"player_season_stats?select=pkey&activity_id=eq.{activity}&season=eq.{season_row['season']}"
                       "&stats=neq.%7B%7D&limit=1"):
            lines.append(f"- Team season for {what}: its page shows no stats this morning, so the ones we have stay")
            continue
        where = f"team_seasons?activity_id=eq.{activity}&season=eq.{season_row['season']}"
        league = played is not None and db.rest("GET", where.replace("?", "?select=season&"))
        if not dry_run:
            if league:
                # The league's reader owns a high school's record and games (team-pages 02): Bound adds the tabs
                # only, by an update (an upsert of the tabs alone fails the season's required columns).
                db.rest("PATCH", where, {"tabs": season_row["tabs"]}, prefer="return=minimal")
            else:
                db.rest("POST", "team_seasons?on_conflict=team_id,activity_id,season", season_row,
                        prefer="resolution=merge-duplicates,return=minimal")
            if rows:  # hidden is never sent, so a hidden player stays hidden
                read_at = today.isoformat() + "T12:00:00Z"
                db.rest("POST", "player_season_stats?on_conflict=team_id,activity_id,season,pkey",
                        [{**r, "read_at": read_at} for r in rows], prefer="resolution=merge-duplicates,return=minimal")
                gone = drop_stale_players(db, activity, season_row["season"], rows, today)
                if gone:
                    lines.append(f"- Team season for {what}: {gone} old player rows removed")
        r = season_row
        conf = f", {r['conf_wins']}-{r['conf_losses']} {r['conf_name']}" if r["conf_name"] else ""
        lines.append(f"- Team season for {what} {r['season']}: {r['wins']}-{r['losses']}"
                     f"{'-' + str(r['ties']) if r['ties'] else ''}{conf}, {len(r['games'])} games, {len(rows)} players, "
                     f"{sum(bool(p['stats']) for p in rows)} with stats")
    return lines


def hidden_kids(db, dry_run):
    """The short names, in small letters, of the high school players hidden at a school's or a parent's ask. Bound gives
    a kid a new id in each sport (22 of 22 kids in two sports, 2027-01-01), so a hidden one is hidden by name on every
    team, each morning: another kid of that name goes too, the safe side."""
    ours = f"player_season_stats?team_id=in.({','.join(HS_SCHOOLS)})"
    names = {p["name"] for p in db.rest("GET", ours + "&select=name&hidden=is.true") or []}
    if names and not dry_run:
        quoted = ",".join('"' + n.replace("\\", "\\\\").replace('"', '\\"') + '"' for n in sorted(names))
        db.rest("PATCH", f"{ours}&hidden=is.false&name=in.({quote(quoted, safe=',')})", {"hidden": True},
                prefer="return=minimal")
    return {n.lower() for n in names}


def drop_stale_players(db, activity, season, rows, today):
    """After a read with players, delete the activity's season rows this read did not return and last read more than 7
    days ago (BP app team-pages 10; Jesse's yes 2026-12-19): a player who left the list, or a row under an older key
    (Apollo's name-keyed rows from before team-pages 06 showed each player twice). A hidden row stays; a read with no
    players, or one 7 days fresh, removes nothing. Returns how many went."""
    if not rows:
        return 0
    keys = ",".join('"' + r["pkey"].replace("\\", "\\\\").replace('"', '\\"') + '"' for r in rows)
    cutoff = (today - timedelta(days=7)).isoformat()
    gone = db.rest("DELETE", f"player_season_stats?activity_id=eq.{activity}&season=eq.{quote(season)}"
                             f"&hidden=is.false&read_at=lt.{cutoff}&pkey=not.in.({quote(keys, safe=',')})",
                   prefer="return=representation")
    return len(gone or [])


# High schools (BP app team-pages 02) ------------------------------------------------------------------------------
# Jesse, 2026-12-08: "highschool is tracked morning after game day", every sport, a score counts when the other school
# agrees. The schools' own Bound pages refuse readers (403), so the score is the school's own row on the state league's
# schedule (each school enters its own; robots.txt allows /api/ and /schools/), ours first. Check 2 is the other
# school's row for the same game, reversed; for a team with no league page we can find, a WJON prep scoreboard printing
# both teams and the score. A disagreement holds the team's whole record back and the morning report names the game.
# No second source: the game counts on the school's own row, and the report says how many games had one.
LEAGUE = "https://www.mshsl.org"
# Our high schools with a team page: their league group and how the league names the team.
SCHOOLS = {"apollo": (635, "St. Cloud Apollo"), "tech": (537, "St. Cloud Tech"), "cathedral": (535, "St. Cloud Cathedral"),
           "sartell": (504, "Sartell"), "rocori": (491, "ROCORI"), "sauk-rapids-rice": (506, "Sauk Rapids-Rice")}
# Sports whose games carry a whole-number score for each team.
SCORED = {"football", "soccer", "volleyball", "basketball", "hockey", "baseball", "softball", "lacrosse", "wrestling",
          "tennis"}
# Meet sports (team-pages 04; Jesse, 2026-12-08: "agree with all", then "yes" to Check-in 1): a dual keeps both scores,
# gymnastics' decimals included ("134.63-134"), and a meet of many teams (the league's row names it, with no score)
# shows the team's place from a WJON results post. Each is stored with its "kind", which team_season() lists apart.
# The one list of meet sports (codebase-health-4 10): each season row carries its sport's scoring, which the Team page
# reads ("points": "563 pts"; "strokes": golf's bare total, lowest wins; "score": gymnastics', bare, its best shown).
MEETS = {"swim": "points", "cross country": "points", "track": "points", "alpine skiing": "points",
         "nordic skiing": "points", "golf": "strokes", "gymnastics": "score"}
# Words in a WJON post that say it is about the sport.
SPORT_WORDS = {"swim": ("swim", "diving"), "cross country": ("cross country",), "track": ("track",),
               "alpine skiing": ("alpine", "ski"), "nordic skiing": ("nordic", "ski"), "golf": ("golf",),
               "gymnastics": ("gymnast",)}
SCORE = re.compile(r"\s*(\d{1,3}(?:\.\d{1,3})?)\s*-\s*(\d{1,3}(?:\.\d{1,3})?)\s*")
# The co-ops a school's teams play as, by the league's name (name_key): St. Cloud's gymnastics is Apollo's, Tech's,
# Cathedral's and Sauk Rapids-Rice's "St. Cloud/SRR"; on its Willmar triangular page Willmar is named most (team-pages 04).
COOPS = {"apollo": {"stcloudsrr"}, "tech": {"stcloudsrr"}, "cathedral": {"stcloudsrr"},
         "sauk-rapids-rice": {"stcloudsrr", "srr"}}
ONE_GENDER = {"volleyball", "softball", "gymnastics"}
OTHER_CHECKS = 150    # league reads a morning for check 2; a game not reached is checked on the team's next read
WJON = "https://wjon.com/category/high-school-sports/feed/"
WJON_DAYS = 3         # a scoreboard posted up to three days after the game
# Meet results posts sit in WJON's Sports category (the conference swim meet's and the state cross country's were not
# in High School Sports), and its feed shows one page only, so the category's sitemap lists them: a post is read
# only when its address speaks of a meet sport or a meet, and not of St. Cloud State's teams.
WJON_SPORTS = "https://wjon.com/sitemap/category/sports.xml"
MEET_POST = re.compile(r"swim|diving|cross-country|track|ski|nordic|alpine|golf|gymnast|meet|invite|conference|"
                       r"section|state|champion|results")
NOT_MEET = re.compile(r"st-cloud-state|scsu|huskies|vikings|twins|wolves|gophers|wild")


def sport_key(name):
    """An activity's sport as (base, gender): "Volleyball (girls)" and the league's "Volleyball, Girls" are both
    ("volleyball", "girls"); "Boys Swim & Dive" is ("swim", "boys")."""
    n = name.lower()
    gender = "girls" if re.search(r"\bgirls?\b|\bwomen", n) else "boys" if re.search(r"\bboys?\b|\bmen\b", n) else None
    # "Basketball - Girls": the hyphen between sport and gender goes too.
    n = re.sub(r"\(.*?\)|\b(girls?|boys?|women'?s|men'?s|varsity)\b|\d+-\d+|[,&]|\s-(?=\s|$)", " ", n)
    n = " ".join(n.split())
    n = {"swim dive": "swim", "swimming diving": "swim", "swim and dive": "swim", "swimming and diving": "swim",
         "track field": "track", "track and field": "track",
         "cross country running": "cross country", "alpine ski": "alpine skiing", "nordic ski": "nordic skiing",
         "nordic ski racing": "nordic skiing"}.get(n, n)
    return n, gender


def same_sport(ours, league):
    (b, g), (lb, lg) = sport_key(ours), sport_key(league)
    return b == lb and (g == lg or (g is None or lg is None) and b in ONE_GENDER)


def league_activities(page):
    """The school's league page's activities: [(id, name, start, end)], dates as "2026-11-16"."""
    m = re.search(r'data-drupal-selector="drupal-settings-json">(.*?)</script>', page, re.S)
    if not m:
        raise RuntimeError("the league's page no longer carries its settings")
    s = json.loads(m[1])
    return [(a["id"], a["name"], d["start"], d["end"]) for a in s["activitiesList"]
            if (d := s["activityDates"].get(str(a["id"])))]


def hs_season(start, end):
    """"2026-11-16".."2027-03-13" is "2026-27"; a season inside one year is that year."""
    a, b = int(start[:4]), int(end[:4])
    return f"{a}-{str(b)[2:]}" if b > a else str(a)


def name_key(name):
    """A school as one word to compare: "St. Cloud Cathedral High School" and "St. Cloud Cathedral" match."""
    n = re.sub(r"\b(high school|secondary school|senior high|school|area|public schools?)\b", " ", (name or "").lower())
    return re.sub(r"[^a-z0-9]", "", n)


def team_keys(rows, school):
    """The names the school's team plays under in one sport's rows: its own, a blank school (the page's own team), and
    the name in the most rows, since the team is in every game of its page and another team only in some. Cathedral's
    girls hockey plays as "St. Cloud", the co-op; a tournament's page lists every team's games (Marshall's, Sep 11)."""
    base = {"", name_key(SCHOOLS[school][1]), name_key(school.replace("-", " "))} | COOPS.get(school, set())
    count, listing = Counter(), Counter()
    for r in rows:
        if (r.get("scores") or "").strip():  # a meet's row ("Quad", no school, no score) says nothing of the team
            count.update({name_key(r.get("school_name")), name_key(r.get("opponent"))})
            listing[name_key(r.get("school_name"))] += 1
    if any(k in base for k in count if k):
        return base  # the team's own name, or its co-op's, is in the rows: the most-named team may be a host's
    best = max(count, key=lambda k: (count[k], k in base, listing[k]), default="")
    return base | {best}


def ours(row, keys):
    return name_key(row.get("school_name")) in keys


def hs_games(rows, today, our_keys):
    """The school's own rows as games played with a score, oldest first: another school's row, a scrimmage, a
    practice, an invite or a JV row is left out, and a row listed twice counts once."""
    from read_events import LOWER, NAMED, PLACEHOLDERS, short_team
    games, seen = [], set()
    for r in sorted(rows, key=lambda r: datetime.strptime(r["event_date"], "%m/%d/%Y")):
        day = datetime.strptime(r["event_date"], "%m/%d/%Y").date()
        other = (r.get("opponent") or "").strip()
        m = SCORE.fullmatch(r.get("scores") or "")
        if m and float(m[1]) == float(m[2]) == 0:
            m = None  # a meet's "0-0 T" placeholder
        flip = m and not ours(r, our_keys) and name_key(other) in our_keys
        if flip:  # a tournament's row from the other side: "St. Cloud 4-3 W" under Litchfield is our 3-4 loss
            other, m = r["school_name"].strip(), (None, m[2], m[1])
        if (not m or day > today or not (flip or ours(r, our_keys)) or other.lower() in PLACEHOLDERS or NAMED.search(other) or LOWER.search(other)
                or re.search(r"\bscrimmage\b", other, re.I)):
            continue
        us, them = num(m[1]), num(m[2])
        key = (day, other.lower(), us, them)
        if key in seen:
            continue
        seen.add(key)
        wl = (r.get("w_l") or "").strip().upper()[:1] or None
        wl = {"W": "L", "L": "W"}.get(wl, wl) if flip else wl
        games.append({"date": day.isoformat(), "opponent": short_team(other), "round": None, "home": None,
                      "us": us, "them": them, "listed": other, "w_l": wl})
    return games


def num(s):
    """A score as the league wrote it: "98" 98, "134.63" 134.63."""
    return float(s) if "." in s else int(s)


ORDINALS = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh",
            "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth",
            "twentieth"]
COUNTS = ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen",
          "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
ORD = r"(\d{1,2})(?:st|nd|rd|th)|" + "|".join(ORDINALS)
GENERIC = {"meet", "invite", "invitational", "girls", "boys", "swim", "swimming", "diving", "and", "the", "of", "at",
           "class", "a", "aa", "aaa", "cross", "country", "track", "field", "golf", "ski", "nordic", "alpine", "high",
           "school", "varsity", "running", "race", "championship", "championships", "mshsl", "team", "true"}


def meet_round(name):
    n = name.lower()
    return ("State" if re.search(r"\bstate\b", n) else "Section" if re.search(r"\bsections?\b", n)
            else "Conference" if re.search(r"\bconference\b|\bclc\b", n) else None)


def meet_time(r):
    """A league row's "3:30 PM" as the app writes a time ("3:30 PM", "7 PM"); its "12:00 AM" is no time yet."""
    from read_events import clock
    t = (r.get("event_time") or "").strip()
    try:
        return None if t in ("", "12:00 AM") else clock(datetime.strptime(t, "%I:%M %p"))
    except ValueError:  # "TBA", "3:30PM": no time, never a morning stopped
        return None


def hs_meets(rows, today, our_keys):
    """The league's meet rows (a meet's name where the opponent goes, no score) as meets, oldest first: the team's own
    or the page's blank school, varsity only, the meets to come too (team-pages 11: the Schedule shows them, "coming"
    until their day), a meet over several days once, on its last day, its first day as "start"."""
    from read_events import LOWER
    meets = {}
    for r in sorted(rows, key=lambda r: datetime.strptime(r["event_date"], "%m/%d/%Y")):
        day = datetime.strptime(r["event_date"], "%m/%d/%Y").date()
        name = " ".join((r.get("opponent") or "").split())
        m = SCORE.fullmatch(r.get("scores") or "")
        if (not name or (m and float(m[1]) + float(m[2]) > 0) or not ours(r, our_keys)
                or LOWER.search(name) or re.search(r"\bscrimmage\b", name, re.I)):
            continue
        if re.search(r"\bdiving\b", name, re.I) and not re.search(r"\bswim", name, re.I):
            continue  # a diving-only meet: the swim meet after it carries the team's place
        if not re.search(r"\b(meet|invite|invitational|open|relays?|championships?|classic|sections?|state|"
                         r"conference|true team|quad|triangular)\b", name, re.I):
            continue  # a dual's row with no score yet ("St. Cloud Tech") is not a meet
        key = re.sub(r"s$", "", name.lower())  # "True Team Section" then "True Team Sections": one meet
        before = meets.get(key)
        if before and day - date.fromisoformat(before["date"]) > timedelta(2):
            meets[f"{key} {before['date']}"], before = before, None  # a name used again weeks later is another meet
        meets[key] = meet_row(r, day, name, today, before)
    return sorted(meets.values(), key=lambda g: g["date"])


def meet_row(r, day, name, today, before=None):
    """One meet as stored: a meet still to come is "coming" (no place to look for yet); a second day keeps the first's
    day as "start" and its time."""
    g = {"kind": "meet", "date": day.isoformat(), "name": name, "round": meet_round(name), "place": None, "of": None,
         "score": None, "time": meet_time(r)}
    if before and before["date"] != g["date"]:
        g |= {"start": before.get("start") or before["date"], "time": before.get("time")}
    if day > today:
        g["check"] = "coming"
    return g


# A wrestling tournament the league lists as a game against the meet ("Kiffmeyer Duels", "Dual"): a meet row named
# for it, never a game in the record (team-pages 11).
TOURNEY = re.compile(r"\b(duels?|dual|invite|invitational|tournament|classic)\b", re.I)


def tourneys(rows, today, our_keys):
    """A wrestling team's tournaments, oldest first, each once: no place is read for them, so a past one is "none"."""
    from read_events import LOWER
    out = {}
    for r in sorted(rows, key=lambda r: datetime.strptime(r["event_date"], "%m/%d/%Y")):
        name = " ".join((r.get("opponent") or "").split())
        if (not TOURNEY.search(name) or not ours(r, our_keys) or LOWER.search(name)
                or (name.lower() == "dual" and (m := SCORE.fullmatch(r.get("scores") or ""))
                    and float(m[1]) + float(m[2]) > 0)):  # a scored "Dual" is a dual whose opponent the league left out
            continue
        day, key = datetime.strptime(r["event_date"], "%m/%d/%Y").date(), name.lower()
        before = out.get(key)
        if before and day - date.fromisoformat(before["date"]) > timedelta(2):
            out[f"{key} {before['date']}"], before = before, None  # "Dual" again next week is another meet
        out[key] = meet_row(r, day, name, today, before)
        out[key].setdefault("check", "none")
    return sorted(out.values(), key=lambda g: g["date"])


def gender_says(text):
    t = text.lower()
    return {g for g, w in (("girls", r"\bgirls?'?\b|\bwomen"), ("boys", r"\bboys?'?\b|\bmen'?s?\b")) if re.search(w, t)}


def meet_place(meet, our_word, gender, sport, posts, until=None, coops=frozenset()):
    """The team's place at a meet from WJON posts within three days of it, about its sport and naming the meet:
    a standings block of "Team - 563" lines (place by order, ties shared; "of N" only when the post says N teams took
    part), or a sentence "Rocori finished seventh". Returns {place, of, score}, None when no post says, or "disagree"
    when two posts give two places. A girls' or boys' heading or sentence must be the team's; with none, the post's.
    A post from the day of the team's next meet (`until`) or later is about that one. A standings line naming the
    school's co-op ("St. Cloud/SRR", `coops` as name_key) is the team's too."""
    day = date.fromisoformat(meet["date"])
    words = [w for w in re.findall(r"[a-z]+", meet["name"].lower()) if w not in GENERIC and len(w) > 2]
    found = []
    for posted, lines in posts:
        if not day <= posted <= day + timedelta(WJON_DAYS) or (until and posted >= until):
            continue
        text = " ".join(lines).lower()
        if not any(w in text for w in SPORT_WORDS[sport]) or (words and not any(w in text for w in words)):
            continue
        post_g = gender_says(text)
        fits = lambda g: (gender in g) if g else (not gender or post_g in (set(), {gender}))
        block, heading = [], ""
        for line in lines + [""]:
            m = re.fullmatch(r"(?:\d{1,2}\.\s*)?([A-Za-z][\w.'/ -]*?)\s*-\s*(\d{1,4}(?:\.\d{1,3})?)", line)
            if m:
                block.append((m[1].strip().lower(), num(m[2])))
                continue
            if len(block) >= 2 and fits(gender_says(heading)):
                at = next((i for i, (n, _) in enumerate(block) if our_word in n or name_key(n) in coops), None)
                if at is not None:
                    score = block[at][1]
                    count = re.search(r"\b(\d{1,2}|" + "|".join(COUNTS) + r") teams\b", text)
                    n = count and (int(count[1]) if count[1].isdigit() else COUNTS.index(count[1]) + 2)
                    found.append({"place": 1 + sum(s != score for _, s in block[:at]),
                                  "of": len(block) if n == len(block) else None, "score": str(score)})
            block, heading = [], line
        for sentence in re.split(r"(?<=[.!?])\s+", " ".join(lines)):
            m = re.search(rf"\b{re.escape(our_word)}\s+(?:finished|took|placed)\s+(?:in\s+)?({ORD})\b", sentence, re.I)
            if m and fits(gender_says(sentence)):
                place = int(m[2]) if m[2] else ORDINALS.index(m[1].lower()) + 1
                found.append({"place": place, "of": None, "score": None})
    if not found:
        return None
    if len({f["place"] for f in found}) > 1:
        return "disagree"
    best = max(found, key=lambda f: (f["of"] is not None, f["score"] is not None))
    return best


def mark(us, them):
    return "W" if us > them else "L" if us < them else "T"


def other_verdict(game, our_keys, rows):
    """Check 2 from the other school's league rows: "agree" when its own row for that day against us has the same
    score, "disagree" when it has another, None when it lists no score for that game. A row of a third team's game
    in a tournament on its page is left alone."""
    opp = name_key(game["_listed"])
    for r in rows:
        if datetime.strptime(r["event_date"], "%m/%d/%Y").date().isoformat() != game["date"]:
            continue
        m = SCORE.fullmatch(r.get("scores") or "")
        s, o = name_key(r.get("school_name")), name_key(r.get("opponent"))
        if not m:
            continue
        if o in our_keys - {""} and s in (opp, ""):
            said = (num(m[2]), num(m[1]))      # theirs first: reversed to ours
        elif s in our_keys - {""} and o == opp:
            said = (num(m[1]), num(m[2]))      # our row, listed on their page too
        else:
            continue
        return "agree" if said == (game["us"], game["them"]) else "disagree"
    return None


SCORE_LINE = re.compile(r"([A-Z][\w.'/ -]*?)\s+(\d{1,3}),\s+([A-Z][\w.'/ -]*?)\s+(\d{1,3})\b")


def wjon_verdict(game, our_word, posts):
    """Check 2 from WJON's prep scoreboards posted within three days of the game: "agree" when a line names both teams
    and the score, "disagree" when a "Team 4, Team 3" line names both with other numbers, else None."""
    opp = game["opponent"].lower().split("/")[0].strip()
    day = date.fromisoformat(game["date"])
    lo, hi = sorted((game["us"], game["them"]))
    for posted, lines in posts:
        if not day <= posted <= day + timedelta(WJON_DAYS):
            continue
        for line in lines:
            low = line.lower()
            if our_word not in low or opp not in low:
                continue
            for a, x, b, y in SCORE_LINE.findall(line):
                x, y = int(x), int(y)
                if our_word in a.lower() and opp in b.lower():
                    return "agree" if (x, y) == (game["us"], game["them"]) else "disagree"
                if opp in a.lower() and our_word in b.lower():
                    return "agree" if (x, y) == (game["them"], game["us"]) else "disagree"
            if re.search(rf"\b{hi}\s*[-–]\s*{lo}\b", line):
                return "agree"
    return None


class Checks:
    """Check 2's reads for one morning, each made once: the league's school list, a school's group, its rows for a
    sport, and WJON's scoreboards."""

    def __init__(self, fetch, today, budget=OTHER_CHECKS):
        self.fetch, self.today, self.left = fetch, today, budget
        self.index, self.groups, self.rows, self.posts = None, {}, {}, None
        self.articles = None
        self.meet_gap = False

    def get(self, url):
        self.left -= 1
        return self.fetch(url)[1]

    def group(self, opponent):
        """The league group of the school an opponent's name stands for ("Hopkins/Park" is Hopkins), or None."""
        if self.index is None:
            self.index = {}
            for page in range(12):
                found = re.findall(r'<a href="/schools/([^"]+)" class="school-teaser__title">([^<]+)</a>',
                                   self.get(f"{LEAGUE}/schools?page={page}"))
                if not found:
                    break
                for slug, name in found:
                    self.index.setdefault(name_key(html.unescape(name)), slug)
        slug = self.index.get(name_key(re.split(r"[/]", opponent)[0]))
        if not slug:
            return None
        if slug not in self.groups:
            m = re.search(r"/group/(\d+)/", self.get(f"{LEAGUE}/schools/{slug}"))
            self.groups[slug] = int(m[1]) if m else None
        return self.groups[slug]

    def league_rows(self, group, act, start):
        if (group, act) not in self.rows:
            self.rows[(group, act)] = json.loads(self.get(
                f"{LEAGUE}/api/team-data/schedule/{group}/varsity/{act}?start_date={start}&end_date={self.today}"))
        return self.rows[(group, act)]

    def wjon(self):
        if self.posts is None:
            self.posts = []
            feed = self.get(WJON)
            for item in feed.split("<item>")[1:]:
                link, when = re.search(r"<link>(.*?)</link>", item), re.search(r"<pubDate>(.*?)</pubDate>", item)
                title = re.search(r"<title>(.*?)</title>", item)
                if not (link and when and title and re.search(r"score|result", title[1], re.I)):
                    continue
                posted = datetime.strptime(when[1][5:16], "%d %b %Y").date()
                if posted < self.today - timedelta(WJON_DAYS + 2):
                    continue
                page = re.sub(r"(?s)<script.*?</script>|<style.*?</style>", "", self.get(link[1]))
                lines = [" ".join(html.unescape(x).split())
                         for x in re.split(r"<(?:p|br|li|h\d|div)[^>]*>", page)]
                self.posts.append((posted, [re.sub(r"<[^>]+>", " ", x) for x in lines if x]))
        return self.posts


    def meet_posts(self, since):
        """WJON's sports posts about a meet since `since`, as (day posted, lines): the category's sitemap read once a
        morning, each post read once. Outside the check budget: a season's first read goes back to its start once
        (team-pages 04's fall), later mornings a few days."""
        if self.articles is None:
            self.articles = {}
            try:
                page = self.fetch(WJON_SPORTS)[1]
            except Exception:
                self.meet_gap = True  # no sitemap this morning: no meet is marked "none", the rest of the read goes on
                return []
            for url, slug, mod in re.findall(r"<loc>(https://wjon\.com/([^<]+?)/)</loc>\s*<lastmod>(\d{4}-\d\d-\d\d)",
                                             page):
                if MEET_POST.search(slug) and not NOT_MEET.search(slug):
                    self.articles[url] = [date.fromisoformat(mod), None]
        out = []
        for url, kept in self.articles.items():
            if kept[0] < since:
                continue  # last changed before `since`: posted before it too
            if kept[1] is None:
                try:
                    page = re.sub(r"(?s)<script(?![^>]*ld\+json).*?</script>|<style.*?</style>", "", self.fetch(url)[1])
                except Exception:
                    self.meet_gap = True  # read again tomorrow; till then no meet is marked "none"
                    continue
                put = re.search(r'"datePublished":"(\d{4}-\d\d-\d\d)', page)
                kept[0] = date.fromisoformat(put[1]) if put else kept[0]
                kept[1] = [y for y in (" ".join(re.sub(r"<[^>]+>", " ", html.unescape(x)).split())
                                       for x in re.split(r"<(?:p|br|li|h\d|div|td|tr)[^>]*>", page)) if y]
            out.append((kept[0], kept[1]))
        return out


def check_meets(meets, kept, school, gender, sport, checks, start):
    """Each meet's place: kept from the last read when it had one (or "none"), else WJON now; "none" once WJON's
    three days are over with nothing. Returns the meets and the ones two posts disagree on."""
    our_word = re.sub(r"^st\. cloud ", "", SCHOOLS[school][1].lower())
    out, wrong = [], []
    for g in meets:
        until = min((date.fromisoformat(m["date"]) for m in meets if m["date"] > g["date"]), default=None)
        before = kept.get((g["date"], g["name"]))
        if g.get("check") == "coming":
            out.append(g)  # no post about a meet still to come
            continue
        if before and before.get("check") not in (None, "coming"):
            g = g | {k: before.get(k) for k in ("place", "of", "score", "check")}
        else:
            # a post about the meet comes on its day or after: older ones are never read (each read is a page load)
            since = max(date.fromisoformat(start), date.fromisoformat(g["date"]))
            got = meet_place(g, our_word, gender, sport, checks.meet_posts(since), until, COOPS.get(school, set()))
            if got == "disagree":
                wrong.append(g)
            elif got:
                g = g | got | {"check": "wjon"}
            elif date.fromisoformat(g["date"]) + timedelta(WJON_DAYS) < checks.today and not getattr(checks, "meet_gap", False):
                g = g | {"check": "none"}
        out.append(g)
    return out, wrong


def check_games(games, kept, school, act, start, checks, keys):
    """Each game's check: kept from the last read when it had one, else asked now. Returns the games with "check" set
    ("school", "wjon", "none" or missing when the morning's reads ran out) and the games two sources disagree on."""
    group, league_name = SCHOOLS[school]
    our_word = re.sub(r"^st\. cloud ", "", league_name.lower())
    out, wrong = [], []
    for g in games:
        g = {k: v for k, v in g.items() if k not in ("listed", "w_l")} | {"_listed": g["listed"], "_wl": g["w_l"]}
        before = kept.get((g["date"], g["opponent"], g["us"], g["them"]))
        if g["_wl"] and g["_wl"] != mark(g["us"], g["them"]):
            wrong.append((g, f"its own row says {g['_wl']} beside {g['us']}-{g['them']}"))
        elif before:
            g["check"] = before
        elif checks.left > 0:
            verdict, how, asked = None, None, 0
            try:
                other = checks.group(g["_listed"])
                if other and other != group and checks.left > 0:
                    verdict, how = other_verdict(g, keys, checks.league_rows(other, act, start)), "school"
                    asked += 1
                if verdict is None and checks.left > 0:
                    verdict, how = wjon_verdict(g, our_word, checks.wjon()), "wjon"
                    asked += 1
            except Exception:
                verdict = None  # a read that failed: the game stays unchecked and is asked again next time
            else:
                if verdict == "agree":
                    g["check"] = how
                # Nothing found: final once every source was asked and WJON's three days are over.
                elif verdict is None and asked and (checks.left > 0 or asked == 2) and (
                        date.fromisoformat(g["date"]) + timedelta(WJON_DAYS) < checks.today):
                    g["check"] = "none"
            if verdict == "disagree":
                wrong.append((g, f"{g['opponent']}'s {'league row' if how == 'school' else 'WJON scoreboard'} "
                                 f"doesn't say {g['us']}-{g['them']}"))
        out.append({k: v for k, v in g.items() if not k.startswith("_")})
    return out, wrong


def hs_due(db, today, team, league_act):
    """A sport played yesterday or the day before, by the league's games the app has."""
    since = (today - timedelta(days=2)).isoformat()
    ids = quote("{" + team + "}", safe="")
    return bool(db.rest("GET", f"club_events?select=id&team_ids=cs.{ids}&source_uid=like.mshsl:{league_act}:*"
                               f"&event_date=gte.{since}&event_date=lt.{today.isoformat()}&status=eq.approved&limit=1"))


def weekly(base, end, today, key):
    """A meet sport's weekly read, until four weeks after its season ends: a coach who enters a place on Bound after
    the team's last meet, or the league's results posted late, still reach the page (team-pages 09). Each team has
    its own weekday (by `key`, its activity id), so the reads spread over the week: all of them on one morning
    (about 35 in winter, Bound's pages 10 s apart) would pass the cloud's 10 minutes a command."""
    return (base in MEETS and today.weekday() == sum(map(ord, str(key))) % 7
            and today <= date.fromisoformat(end) + timedelta(28))


SECTION = re.compile(r"\b([1-8])\s*(A{1,4})\b")


def hs_lines(db, today, dry_run, every=False, fetch=run.fetch, budget=OTHER_CHECKS, league=None):
    """The morning's high school step: each due sport of each school read, checked and written; one line each."""
    teams = db.rest("GET", "teams?select=id,name,short_name,aliases")
    acts = db.rest("GET", "team_activities?select=id,team_id,name&fielded_by=is.null"
                          f"&team_id=in.({','.join(SCHOOLS)})")
    have = {(s["activity_id"], s["season"]): s for s in db.rest(
        "GET", f"team_seasons?select=activity_id,season,games&team_id=in.({','.join(SCHOOLS)})")}
    checks, lines = Checks(fetch, today, budget), []
    league = league or League(fetch)
    for school, (group, _) in SCHOOLS.items():
        if not any(a["team_id"] == school and sport_key(a["name"])[0] in SCORED | set(MEETS) for a in acts):
            continue
        try:
            sports = league_activities(fetch(f"{LEAGUE}/group/{group}/full-schedule")[1])
        except Exception as e:
            lines.append(f"- High school seasons for {school} not read: {' '.join(str(e).split())[:160]}")
            continue
        for a in (a for a in acts if a["team_id"] == school):
            base, gender = sport_key(a["name"])
            if base not in SCORED | set(MEETS):
                continue
            match = [s for s in sports if same_sport(a["name"], s[1]) and s[2] <= today.isoformat()]
            if not match:
                continue
            act, _, start, end = match[0]
            name, what = hs_season(start, end), f"{school} {a['name']}"
            # the league's end date can be a typo a year out (girls' swim 2026-08-17 to 2027-11-20): no season runs
            # past seven months for the league's results and the Sunday re-read
            end = min(end, (date.fromisoformat(start) + timedelta(214)).isoformat())
            prior = have.get((a["id"], name))
            # a meet once "coming" is read again on the morning after its day, for its place
            unchecked = any("check" not in g or g["check"] == "coming" and g["date"] < today.isoformat()
                            for g in (prior or {}).get("games") or [])
            if (prior and not every and not unchecked and not weekly(base, end, today, a["id"])
                    and not hs_due(db, today, school, act)):
                continue
            try:
                rows = json.loads(fetch(f"{LEAGUE}/api/team-data/schedule/{group}/varsity/{act}"
                                        f"?start_date={start}&end_date={end}")[1])
            except Exception as e:
                lines.append(f"- High school season for {what} not read: {' '.join(str(e).split())[:160]}")
                continue
            keys = team_keys(rows, school)
            games = hs_games(rows, today, keys)
            meets = hs_meets(rows, today, keys) if base in MEETS else []
            if base == "wrestling":
                meets = tourneys(rows, today, keys)
                taken = {(m["date"], m["name"]) for m in meets}
                games = [g for g in games if (g["date"], g["listed"]) not in taken]
            bound, slug = [], BOUND_MEETS.get((base, gender))
            if slug:
                try:
                    year = school_year("football", season("football", today))
                    bound = bound_meets(fetch(f"{BOUND}/{HS_SCHOOLS[school]}/{slug}/v/stats/{year}",
                                              headers={"User-Agent": BOUND_UA})[1])
                except Exception as e:  # no Bound page this morning: WJON alone, as before
                    lines.append(f"- Bound meets for {what} not read: {' '.join(str(e).split())[:120]}")
            sections = {SECTION.search(g["name"]).groups() for g in meets
                        if g["round"] == "Section" and SECTION.search(g["name"])}
            places = [{"first": g["date"], **{k: g[k] for k in ("date", "name", "round", "place", "of", "score")}}
                      for g in (prior or {}).get("games") or [] if g.get("check") == "mshsl"]
            kept_rounds = {p["round"] for p in places}  # a round read once (on the Mac, for a picture) is not fetched again
            if base in MEETS:
                try:
                    places += league_places([r for r in league.results(act, match[0][1], gender, {start[:4], end[:4]},
                                                                       sections) if r[0] not in kept_rounds],
                                            league.text, SCHOOLS[school][1], COOPS.get(school, set()), base,
                                            start, end)
                except Exception as e:  # the league's results not read: Bound's and WJON's places stand
                    lines.append(f"- League results for {what} not read: {' '.join(str(e).split())[:120]}")
            if not games and not meets and not bound and not places:
                continue  # nothing scored yet: the page keeps "No games yet"
            kept = {(g["date"], g["opponent"], g["us"], g["them"]): g["check"]
                    for g in (prior or {}).get("games") or [] if g.get("check") in ("school", "wjon", "none")
                    and "opponent" in g}
            games, wrong = check_games(games, kept, school, act, start, checks, keys)
            if wrong:
                lines.append(f"- High school record for {what} waits: " + "; ".join(
                    f"{g['date']} vs {g['opponent']}, {why}" for g, why in wrong))
                continue
            for g in games:
                g["team_id"] = team_id(g["opponent"], teams)
                if base in MEETS:
                    g["kind"] = "dual"
            if meets:
                meets, clash = check_meets(meets, {(g["date"], g.get("name")): g for g in (prior or {}).get("games")
                                                   or [] if g.get("kind") == "meet"}, school, gender, base, checks,
                                           start)
                if clash:
                    lines.append(f"- High school meets for {what}: two WJON posts give two places for "
                                 + ", ".join(f"{g['name']} ({g['date']})" for g in clash))
            if bound:
                meets, clash = with_bound(meets, games, bound)
                if clash:
                    lines.append(f"- High school meets for {what}: Bound and WJON give two places for "
                                 + ", ".join(f"{g['name']} ({g['date']})" for g in clash) + "; Bound's shows")
            if places:
                meets, clash = with_league(meets, games, places)
                if clash:
                    lines.append(f"- High school meets for {what}: the league's results give another place for "
                                 + ", ".join(f"{g['name']} ({g['date']})" for g in clash) + "; Bound's or WJON's shows")
            marks = [mark(g["us"], g["them"]) for g in games]
            row = {"team_id": school, "activity_id": a["id"], "season": name, "wins": marks.count("W"),
                   "losses": marks.count("L"), "ties": marks.count("T"), "conf_name": None, "conf_wins": None,
                   "conf_losses": None, "conf_ties": None,
                   "games": sorted(games + meets, key=lambda g: g["date"]), "scoring": MEETS.get(base), "live": False,
                   "source_url": f"{LEAGUE}/group/{group}/full-schedule", "read_at": today.isoformat() + "T12:00:00Z"}
            if not dry_run:
                try:
                    db.rest("POST", "team_seasons?on_conflict=team_id,activity_id,season", row,
                            prefer="resolution=merge-duplicates,return=minimal")
                except Exception as e:  # one write timing out is one line; the other teams still write
                    lines.append(f"- High school season for {what} not written: {' '.join(str(e).split())[:160]}")
                    continue
            two = sum(g.get("check") in ("school", "wjon") for g in games)
            placed = sum(g["place"] is not None for g in meets)
            new = placed - sum(g.get("kind") == "meet" and g.get("place") is not None
                               for g in (prior or {}).get("games") or [])
            lines.append(f"- High school season for {what} {name}: {row['wins']}-{row['losses']}"
                         f"{'-' + str(row['ties']) if row['ties'] else ''}, {len(games)} games, {two} confirmed by "
                         f"a second source" + (f"; {len(meets)} meets, {placed} with a place ({new} new)" if meets else ""))
    if league.pictures:
        lines.append("- League results that are pictures, read on the Mac only (team_seasons.py --high-schools --all): "
                     + ", ".join(league.pictures))
    return lines


# --- Finals against the schools' own schedules (BP app team-pages 12) -------------------------------------------------

def final_check(db):
    """(how many finals were read, how many a school's own schedule also has, a line for each that differs). An Event's final follows its
    team_ids' order (team_season() reads final_score[side]); five college away games were stored the other way round
    and each team page named the wrong winner (2026-12-26). Each approved Event with two teams and a final is held
    against the newest season read of each of its teams (team_seasons.games) by school, other team, day and sport, so
    another sport's game between the same schools that day stays out, and a doubleheader agrees when either game does."""
    acts = {a["id"]: a for a in db.rest("GET", "team_activities?select=id,team_id,name,fielded_by,coop&limit=5000") or []}
    newest = {}
    for s in db.rest("GET", "team_seasons?select=activity_id,games&order=read_at.desc&limit=1000") or []:
        newest.setdefault(s["activity_id"], s)  # as team_season() takes it
    played = {}  # (school, other team, day): [(the activity's name, us, them)]
    for s in newest.values():
        a = acts.get(s["activity_id"])
        for g in (s.get("games") or []) if a else []:
            if g.get("team_id") and g.get("us") is not None and g.get("them") is not None:
                for school in {a.get("fielded_by") or a["team_id"], a.get("coop")} - {None}:
                    played.setdefault((school, g["team_id"], g["date"]), []).append((a["name"], float(g["us"]), float(g["them"])))
    if not played:
        return 0, 0, []
    rows = db.rest("GET", "club_events?select=id,title,event_date,sport,team_ids,final_score&status=eq.approved"
                          "&cancelled_at=is.null&final_score=not.is.null&team_ids=not.is.null"
                          f"&event_date=gte.{min(k[2] for k in played)}&order=event_date.desc&limit=1000") or []
    checked, lines = 0, []
    for r in rows:
        ids, final, sport = r["team_ids"], r["final_score"], r.get("sport") or ""
        if len(ids) != 2 or len(final) != 2 or "·" in sport:  # a JV's "Basketball · JV" has no season of its own
            continue
        day = date.fromisoformat(str(r["event_date"])[:10])
        # Each of its teams with a schedule that has the game: (school, the app's score its way round, the schedule's).
        held = [(school, (final[side], final[1 - side]), theirs) for side, school in enumerate(ids)
                if (theirs := [(us, them) for name, us, them in played.get((school, ids[1 - side], day.isoformat()), [])
                               if same_sport(name, sport)])]
        checked += bool(held)
        differ = next(((school, ours, theirs[0]) for school, ours, theirs in held if ours not in theirs), None)
        if differ:
            school, ours, (us, them) = differ
            lines.append(f"- Final differs: {r['title']}, {day:%a %b} {day.day} ({r['id'][:8]}): the app has {school} "
                         f"{ours[0]}-{ours[1]}, its own schedule has {us:g}-{them:g}"
                         + (", the other way round" if (them, us) == ours and us != them else ""))
    return len(rows), checked, lines[::-1]  # oldest first, as the report reads


def final_lines(db):
    """The morning report's lines: each final that differs from a school's own schedule, under one count. It changes
    no score; a chat settles each against the school's page. Nothing differs: no line. Finals in the app and none
    held against a schedule is a line too: a check that holds nothing would read as a clean morning."""
    try:
        read, checked, lines = final_check(db)
    except Exception as e:  # never a lost report
        return [f"[morning] finals against schedules failed: {' '.join(str(e).split())[:200]}"]
    if read and not checked:
        return [f"[morning] finals against schedules: none of {read} finals is in a school's own schedule, so none was checked"]
    return [f"Finals: {len(lines)} of {checked} differ from a school's own schedule (no score changed)"] + lines if lines else []


SCHEDULE = """<span class="flex-item-1">Overall</span> <span class="flex-item-1">12-0</span>
<span class="flex-item-1">Conf</span> <span class="flex-item-1">9-0</span>
"schoolAttributes":{"Name":"Saint John's University","Division":"DIII","Conference":"MIAC"}
<li class="sidearm-schedule-game sidearm-schedule-home-game W sidearm-schedule-game-completed" data-x>
 <div class="sidearm-schedule-game-opponent-date flex-item-1"> <span>Sep 5 (Sat)</span> <span>1 p.m.</span> </div>
 <div class="sidearm-schedule-game-opponent-name"> <a href="x">UW-La Crosse </a> </div>
 <div class="sidearm-schedule-game-result text-italic"> <span></span> <span>W,</span> <span>24-21</span> </div>
</li>
<li class="sidearm-schedule-game sidearm-schedule-away-game L sidearm-schedule-game-completed" data-x>
 <div class="sidearm-schedule-game-opponent-date flex-item-1"> <span>Jan 9 (Sat)</span> </div>
 <div class="sidearm-schedule-game-opponent-name"> <a href="x">#15 Hamline University</a> (MIAC Final)</div>
 <div class="sidearm-schedule-game-result text-italic"> <span>L,</span> <span>70-81</span> </div>
</li>
<li class="sidearm-schedule-game sidearm-schedule-away-game upcoming-game" data-x>
 <div class="sidearm-schedule-game-opponent-date flex-item-1"> <span>Feb 2 (Tue)</span> </div>
</li>"""
STATS = """<caption class="hide">Individual Passing Statistics</caption><tbody><tr>
 <td class="hide-on-medium-down text-center">1</td><th scope="row"><a role="button" data-player-id="1">Feeney, Trey</a>
 <button><span class="mobile-jersey-number">1</span> Feeney, Trey</button></th>
 <td data-label="GP" class="text-center">12</td><td data-label="RTG">191.55</td><td data-label="CMP">426</td>
 <td data-label="ATT">532</td><td data-label="INT">8</td><td data-label="YDS">4972</td><td data-label="TD">58</td></tr>
 <tr><th scope="row">Total</th><td data-label="GP">12</td></tr></tbody></table>
<caption class="hide">Individual Defensive Statistics</caption><tbody><tr><th scope="row">
 <a data-player-id="2">Melvin Jr., Sedric</a><span class="mobile-jersey-number">3</span></th>
 <td data-label="GP">10</td><td data-label="TOT">71.0</td><td data-label="TFL-YDS">7.5-19</td>
 <td data-label="SCK-YDS">0.5-5</td><td data-label="INT">2</td></tr></tbody></table>"""


def bound_page(started=True, stats=None):
    """A small Bound stats page, its data packed the way Nuxt packs it (each value an index into one list); not
    `started`, a season with a list of players and nothing else; `stats`, its stat tables in place of football's."""
    def side(team, name, score, home):
        return {"IDTeam": team, "Name": name, "Score": score, "HomeFlag": home}
    game = {"FinalFlag": True, "HeadToHeadFlag": True, "Status": "active", "ExhibitionFlag": False,
            "StartDateTime": "2026-09-05T00:00:00.000Z", "Timezone": "America/Chicago",
            "TeamDictionary": {"a": side("us", "Sauk Rapids-Rice", 21, False), "b": side("m", "Monticello", 14, True)}}
    data = {"GET /api/teams/slug/mn/fb/2026-27/saukrapidsrice/v": {
        "IDTeam": "us", "Wins": 1, "Losses": 0, "Ties": 0,
        "CompDictionary": {"g1": game, "g2": {**game, "ExhibitionFlag": True}, "g3": {**game, "FinalFlag": False}},
        "AthleteDictionary": {"z": {"FirstName": "Aiden", "LastName": "Zimmer"},
                              "z2": {"FirstName": "Alex", "LastName": "Zimmer", "Active": True, "JerseyNumberHome": "12"},
                              "r1": {"FirstName": "bo", "LastName": "Lund", "JerseyNumberHome": "44", "Active": True,
                                     "YearInSchool": "08",
                                     "Position1": "WR", "Position2": "DB"},
                              "r2": {"FirstName": "Cy", "LastName": "Moe", "JerseyNumberHome": "00 or 1",
                                     "Active": True, "Position1": None},
                              "fifth": {"FirstName": "Flo", "LastName": "Orr", "Active": True, "YearInSchool": "05"},
                              "gone": {"FirstName": "Di", "LastName": "Ness", "Active": False},
                              "half": {"FirstName": "Ed", "LastName": None, "Active": True}}},
        "POST /api/teams/us/stats {}": [{"Title": "Passing", "HeaderItems": [
            {"MetricId": "m1", "Abbr": "C/ATT"}, {"MetricId": "m2", "Abbr": "YDS"}, {"MetricId": "m3", "Abbr": "TDS"}],
            "Rows": [{"CompetitorType": "athlete", "AthleteId": "z",
                      "AthleteData": {"FullName": "Aiden Zimmer", "JerseyNumberHome": "9", "PositionDisplay": "QB/DB"},
                      "MetricItems": [{"MetricId": "m1", "ValueDisplay": "96/165"},
                                      {"MetricId": "m2", "ValueDisplay": "1402"}, {"MetricId": "m3", "ValueDisplay": "7"}]},
                     {"CompetitorType": "athlete", "AthleteId": "z2", "AthleteData": {}, "MetricItems": []},
                     {"CompetitorType": "athlete", "AthleteId": "fifth", "AthleteData": {}, "MetricItems": []}]}]}
    if stats is not None:
        data["POST /api/teams/us/stats {}"] = stats
    if not started:
        data = {"GET /api/teams/slug/x": {**data["GET /api/teams/slug/mn/fb/2026-27/saukrapidsrice/v"],
                                          "Wins": 0, "CompDictionary": {}}}
    flat = []

    def put(v):
        flat.append(None)
        i = len(flat) - 1
        flat[i] = ({k: put(x) for k, x in v.items()} if isinstance(v, dict) else [put(x) for x in v]
                   if isinstance(v, list) else v)
        return i
    put({"data": data})
    return f'<script type="application/json" id="__NUXT_DATA__">{json.dumps(flat)}</script>'


def selftest():
    ok = True

    def check(what, got, want):
        nonlocal ok
        if got != want:
            ok = False
            print(f"FAIL {what}: {got!r} != {want!r}")
    check("fall season", season("football", date(2026, 12, 8)), "2026")

    class Gone:
        calls = []

        def rest(self, method, path, body=None, prefer=None):
            self.calls.append((method, path))
            return [{"pkey": "x"}, {"pkey": "y"}]
    fake = Gone()
    check("stale players: a read's keys stay, quoted, and only old unhidden rows of its season go",
          (drop_stale_players(fake, "a1", "2026-27", [{"pkey": "4·D. Sells"}, {"pkey": 'T. "Tj" Lee'}], date(2026, 12, 20)),
           fake.calls),
          (2, [("DELETE", "player_season_stats?activity_id=eq.a1&season=eq.2026-27&hidden=is.false"
                          "&read_at=lt.2026-12-13&pkey=not.in.(%224%C2%B7D.%20Sells%22,%22T.%20%5C%22Tj%5C%22%20Lee%22)")]))
    check("stale players: a read with none removes nothing", drop_stale_players(fake, "a1", "2026", [], date(2026, 12, 20)), 0)
    check("winter season in January", season("hockey", date(2027, 1, 9)), "2026-27")
    check("spring season", season("baseball", date(2026, 12, 8)), "2026")
    s = schedule(SCHEDULE, "2026-27")
    check("record", (s["overall"], s["conf"], s["conf_name"]), ((12, 0, 0), (9, 0, 0), "MIAC"))
    check("games played only, a January game in the next year, a loss ours first",
          [(g["date"], g["opponent"], g["home"], g["us"], g["them"]) for g in s["games"]],
          [("2026-09-05", "UW-La Crosse", True, 24, 21), ("2027-01-09", "Hamline University", False, 70, 81)])
    check("a round kept apart", [g["round"] for g in s["games"]], [None, "MIAC Final"])
    p = stats(STATS, TABS["football"])
    check("a player's line by label, renamed, the total left out", p["Trey Feeney"],
          {"uni": "1", "stats": {"Passing": {"GP": "12", "CMP": "426", "ATT": "532", "YDS": "4972", "TD": "58",
                                             "INT": "8"}}})
    check("made-and-yards cells keep the count", p["Sedric Melvin Jr."]["stats"]["Defense"],
          {"GP": "10", "TOT": "71.0", "TFL": "7.5", "SACK": "0.5", "INT": "2"})
    teams = [{"id": "hamline", "name": "Hamline", "short_name": "Hamline"}, {"id": "uw-lax", "name": "UW-La Crosse"}]
    check("an opponent's long name finds our team", team_id("Hamline University", teams), "hamline")
    check("no team for a stranger", team_id("Hanover College", teams), None)
    check("tabs for the page", tab_rows(TABS["football"])[3]["leaders"][0], {"col": "TOT", "label": "Tackles",
                                                                            "unit": "tackles", "also": None})
    check("Bound's school year", [school_year("football", "2026"), school_year("hockey", "2026-27"),
                                  school_year("baseball", "2027")], ["2026-27", "2026-27", "2026-27"])
    check("a kid's name", short_name("Payten", "Remer"), "P. Remer")
    check("a name typed in capitals", [short_name("AL", x) for x in ("REMER", "MCKAY", "O'NEIL-ROSS", "Van Dyke")],
          ["A. Remer", "A. McKay", "A. O'Neil-Ross", "A. Van Dyke"])
    b = bound_team(bound_page(), BOUND_TABS["football"])
    check("Bound's record and games: the scrimmage and the game not played left out, the date in Minnesota",
          b[:2], ((1, 0, 0), [{"date": "2026-09-04", "opponent": "Monticello", "round": None, "home": False,
                               "us": 21, "them": 14}]))
    check("Bound's lines: C/ATT split, renamed, by Bound's athlete id", b[2]["z"],
          {"name": "A. Zimmer", "uni": "9", "pos": "QB/DB",
           "stats": {"Passing": {"CMP": "96", "ATT": "165", "YDS": "1402", "TD": "7"}}})
    check("two players one short name: both kept, each her own",
          sorted(k for k, p in b[2].items() if p["name"] == "A. Zimmer"), ["z", "z2"])
    check("a player with no stats, or an empty row of them, is on the list; one who left, with half a name or in 5th grade is not",
          {k: p for k, p in b[2].items() if not p["stats"]},
          {"z2": {"name": "A. Zimmer", "uni": "12", "pos": None, "stats": {}},
           "r1": {"name": "B. Lund", "uni": "44", "pos": "WR/DB", "stats": {}},
           "r2": {"name": "C. Moe", "uni": None, "pos": None, "stats": {}}})
    read = lambda started: read_bound("t", "a", "saukrapidsrice", "fb", "football", date(2026, 12, 8), [],
                                      fetch=lambda url, headers: (200, bound_page(started)))
    check("a team's rows: its stats and its list", len(read(True)[1]), 4)
    check("a list of players before the season starts writes nothing", read(False), (None, []))
    v = bound_team(bound_page(stats=[{"Title": "Offense", "HeaderItems": [
        {"MetricId": "m1", "Abbr": "SP"}, {"MetricId": "m2", "Abbr": "KLS"}, {"MetricId": "m3", "Abbr": "AST"}],
        "Rows": [{"CompetitorType": "athlete", "AthleteId": "r1", "AthleteData": {"PositionDisplay": "OH"}, "MetricItems": [
            {"MetricId": "m1", "ValueDisplay": "40"}, {"MetricId": "m2", "ValueDisplay": "223"},
            {"MetricId": "m3", "ValueDisplay": "9"}]}]}]), BOUND_TABS["volleyball"])
    check("volleyball's kills and assists, by our column names", v[2]["r1"],
          {"name": "B. Lund", "uni": "44", "pos": "OH", "stats": {"Offense": {"SP": "40", "K": "223", "AST": "9"}}})

    class Kept:
        """A league season already written; `had` says the table holds stats, `hide` the kids hidden."""
        def __init__(self, had, hide=()):
            self.had, self.hide, self.wrote = had, hide, []

        def rest(self, method, path, body=None, prefer=None):
            if method != "GET":
                self.wrote += [(method, path.split("?")[0], sorted(r["name"] for r in body) if isinstance(body, list)
                                else None)]
                return []
            if path.startswith("team_activities"):
                return [{"id": "a", "team_id": "sauk-rapids-rice", "name": "Football"}]
            if "name=match" in path:
                return [{"name": "C. MoE"}] * self.had
            if path.startswith("player_season_stats"):
                return [{"name": n} for n in self.hide] if "hidden" in path else [{"pkey": "z"}] * self.had
            return [{"season": "2026"}] if path.startswith("team_seasons") else []

    def morning(db, page):
        global read_bound
        real = read_bound
        read_bound = lambda *a, **k: real(*a, **{**k, "fetch": lambda url, headers: (200, page)})
        try:
            return kept_lines(db, date(2026, 12, 8), False, every=True), db.wrote
        finally:
            read_bound = real
    colleges, TEAMS[:] = TEAMS[:], []
    empty = bound_page(stats=[])
    try:
        said, wrote = morning(Kept(had=True), empty)
        check("a page that lost its stats leaves ours as they are, and says so",
              (wrote, ["the ones we have stay" in x for x in said]), ([], [True]))
        check("a team with no stats yet writes its list", [w[2] for w in morning(Kept(had=False), empty)[1] if w[2]],
              [["A. Zimmer", "B. Lund", "C. Moe"]])
        wrote = morning(Kept(had=True, hide=["B. LUND"]), bound_page())[1]
        check("a kid hidden on one team is left out of another, and an inner capital comes from a player's other team",
              [w[2] for w in wrote if w[2]], [["A. Zimmer", "A. Zimmer", "C. MoE"]])
        check("and is hidden on every team she is on already", wrote[0], ("PATCH", "player_season_stats", None))
    finally:
        TEAMS[:] = colleges
    # High schools
    check("our name and the league's match", [same_sport(a, b) for a, b in [
        ("Volleyball (girls)", "Volleyball, Girls"), ("Girls Hockey", "Hockey, Girls"), ("Boys Hockey", "Hockey, Girls"),
        ("Football", "Football"), ("Girls Wrestling", "Wrestling"), ("Softball", "Softball, Girls")]],
        [True, True, False, True, False, True])
    check("a season across New Year", (hs_season("2026-11-16", "2027-03-13"), hs_season("2026-08-10", "2026-11-28")),
          ("2026-27", "2026"))
    row = lambda d, o, s, wl="", who="": {"event_date": d, "opponent": o, "scores": s, "w_l": wl, "school_name": who}
    rows = [row("8/29/2026", "Apollo Scrimmage", "7-0"), row("9/3/2026", "Holdingford", "6-7"),
            row("9/3/2026", "Holdingford", "6-7"), row("9/11/2026", "Atwater-Cosmos-Grove City", ""),
            row("8/28/2026", "HLWW Invite", "0-0", "T"), row("9/14/2026", "St. Cloud Apollo", "21-14", "W"),
            row("9/20/2026", "Willmar JV", "3-1"), row("12/20/2026", "Sartell", "1-0")]
    rows.append(row("9/3/2026", "Willmar", "2-0", "W", "Maple Grove"))
    rows.append(row("9/12/2026", "St. Cloud Cathedral", "4-3", "W", "Litchfield"))
    keys = team_keys(rows, "cathedral")
    check("a tournament's other teams", ours(rows[-2], keys), False)
    coop = [row("11/21/2026", "Anoka", "2-3", "L", "St. Cloud"), row("11/24/2026", "Willmar", "3-2", "W", "St. Cloud"),
            row("11/27/2026", "North Wright County", "3-3", "T", "Rogers"), row("12/5/2026", "St. Cloud", "0-4", "L", "Roseau")]
    ck = team_keys(coop, "cathedral")
    check("a co-op's name is the team's: Cathedral girls hockey is St. Cloud",
          [(g["opponent"], g["us"], g["them"]) for g in hs_games(coop, date(2026, 12, 8), ck)],
          [("Anoka", 2, 3), ("Willmar", 3, 2), ("Roseau", 4, 0)])
    wrestle = [row("12/3/2026", "Quad", ""), row("12/4/2026", "Defender Open", ""), row("12/5/2026", "STMA Invite", ""),
               row("12/3/2026", "Glencoe-Silver Lake/LP", "12-60", "L", "St. Cloud")]
    check("one dual among meets: the school listing it is us",
          [(g["opponent"], g["us"]) for g in hs_games(wrestle, date(2026, 12, 8), team_keys(wrestle, "cathedral"))],
          [("Glencoe-Silver Lake-LP", 12)])
    games = hs_games(rows, date(2026, 12, 8), keys)
    check("scored varsity games only, once each, short names, nothing ahead",
          [(g["date"], g["opponent"], g["us"], g["them"]) for g in games],
          [("2026-09-03", "Holdingford", 6, 7), ("2026-09-12", "Litchfield", 3, 4), ("2026-09-14", "Apollo", 21, 14)])
    games = [games[0], games[2]]
    g0 = dict(games[0], _listed="Holdingford")
    hold = [row("9/3/2026", "St. Cloud Cathedral", "7-6", "W", "Holdingford")]
    check("the other school's row agrees", other_verdict(g0, keys, hold), "agree")
    check("the other school's row disagrees", other_verdict(g0, keys, [row("9/3/2026", "St. Cloud Cathedral",
                                                                           "7-5")]), "disagree")
    check("no row that day", other_verdict(g0, keys, [row("9/4/2026", "St. Cloud Cathedral", "7-6")]), None)
    check("a third team's tournament row on their page is left alone",
          other_verdict(g0, keys, [row("9/3/2026", "St. Cloud Cathedral", "2-0", "W", "Eastview")] + hold), "agree")
    check("a school's long name", name_key("St. Cloud Cathedral High School") == name_key("St. Cloud Cathedral"), True)
    posts = [(date(2026, 9, 4), ["OTHER SCORES", "Holdingford 7, Cathedral 6", "Brainerd held off Tech for a 5-4 win"])]
    check("WJON's score line agrees", wjon_verdict(games[0], "cathedral", posts), "agree")
    check("WJON's score line disagrees", wjon_verdict(games[0], "cathedral",
                                                       [(date(2026, 9, 4), ["Holdingford 9, Cathedral 6"])]), "disagree")
    check("WJON too late", wjon_verdict(games[0], "cathedral", [(date(2026, 9, 9), ["Holdingford 7, Cathedral 6"])]),
          None)

    class Fake:
        def __init__(self):
            self.left, self.today, self.asked = 9, date(2026, 12, 8), []

        def group(self, name):
            return {"Holdingford": 246}.get(name)

        def league_rows(self, group, act, start):
            self.asked.append(group)
            return hold

        def wjon(self):
            return []
    fake = Fake()
    out, wrong = check_games(games, {}, "cathedral", 128, "2026-08-10", fake, keys)
    check("check 2: the other school's row, then WJON, then none", [g.get("check") for g in out], ["school", "none"])
    check("nothing disagrees", wrong, [])
    out, _ = check_games(games, {("2026-09-03", "Holdingford", 6, 7): "school"}, "cathedral", 128, "2026-08-10",
                         Fake(), keys)
    check("a game checked before isn't read again", out[0]["check"], "school")
    bad = [dict(games[1], w_l="L")]
    check("its own row's W/L against its score holds the record", len(check_games(bad, {}, "cathedral", 128,
                                                                                  "2026-08-10", Fake(), keys)[1]), 1)
    # Meet sports (team-pages 04)
    check("a sport and its gender after a hyphen", [sport_key(n) for n in ("Swimming & Diving - Girls",
          "Basketball - Girls", "Swim and Dive - Boys", "Gymnastics", "Nordic Ski Racing - Boys")],
          [("swim", "girls"), ("basketball", "girls"), ("swim", "boys"), ("gymnastics", None), ("nordic skiing", "boys")])
    swim = [row("9/3/2026", "Brainerd", "98-88", "W", "Sartell"), row("9/26/2026", "Brainerd Invite", "0-0", "T"),
            row("10/9/2026", "True Team Section", ""), row("10/10/2026", "True Team Sections", ""),
            row("10/20/2026", "St. Cloud Tech", "", "", "Sartell"),
            row("10/29/2026", "Central Lakes Conference JV Diving Meet", ""),
            row("10/29/2026", "Central Lakes Conference Diving Meet", ""),
            row("10/31/2026", "Central Lakes Conference Meet", ""), row("11/12/2026", "Section 6A Girls Swim Meet", ""),
            row("11/13/2026", "Section 6A Girls Swim Meet", ""), row("12/20/2026", "Holiday Invite", "")]
    sk = team_keys(swim, "sartell")
    check("a meet's 0-0 is no game", [(g["opponent"], g["us"]) for g in hs_games(swim, date(2026, 12, 8), sk)],
          [("Brainerd", 98)])
    check("meets: no JV, no diving-only meet, a dual with no score left out, a meet over two days once, its round",
          [(m["date"], m["name"], m["round"]) for m in hs_meets(swim, date(2026, 12, 8), sk)],
          [("2026-09-26", "Brainerd Invite", None), ("2026-10-10", "True Team Sections", "Section"),
           ("2026-10-31", "Central Lakes Conference Meet", "Conference"),
           ("2026-11-13", "Section 6A Girls Swim Meet", "Section"), ("2026-12-20", "Holiday Invite", None)])
    # Meets to come (team-pages 11): kept, "coming", with the league's time; a two-day meet keeps its first day.
    ahead = [dict(r, event_time=t) for r, t in zip(swim, ["4:00 PM"] * 8 + ["5:30 PM", "10:00 AM", "12:00 AM"])]
    got = {m["name"]: m for m in hs_meets(ahead, date(2026, 12, 8), sk)}
    check("a meet to come is coming, no time when the league has none", (got["Holiday Invite"].get("check"),
          got["Holiday Invite"]["time"]), ("coming", None))
    check("a two-day meet: its last day, its first as start, the first day's time",
          [got["Section 6A Girls Swim Meet"].get(k) for k in ("date", "start", "time", "check")],
          ["2026-11-13", "2026-11-12", "5:30 PM", None])
    check("the league's 4:00 PM is the app's 4 PM", got["Central Lakes Conference Meet"]["time"], "4 PM")
    check("a meet to come isn't looked for on WJON", check_meets([got["Holiday Invite"]], {}, "sartell", "girls",
          "swim", None, "2026-08-17")[0][0]["check"], "coming")
    wr = [row("12/3/2026", "Bemidji", "42-30", "W", "ROCORI"), row("1/9/2027", "Kiffmeyer Duels", "", "", "ROCORI"),
          row("12/4/2026", "Foley Invitational", "120-80", "W", "ROCORI"),
          row("12/5/2026", "Dual", "30-36", "L", "ROCORI"), row("12/5/2026", "Little Falls", "", "", "Little Falls")]
    wk = team_keys(wr, "rocori")
    check("a wrestling tournament is a meet row, past or to come", [(m["date"], m["name"], m["check"])
          for m in tourneys(wr, date(2026, 12, 8), wk)],
          [("2026-12-04", "Foley Invitational", "none"), ("2027-01-09", "Kiffmeyer Duels", "coming")])
    check("a scored 'Dual' row stays a game", [g["opponent"] for g in hs_games(wr, date(2026, 12, 8), wk)],
          ["Bemidji", "Dual"])
    check("a league time it can't read is none", meet_time({"event_time": "TBA"}), None)
    twice = [row("9/1/2026", "Quad", ""), row("9/2/2026", "Quad", ""), row("10/6/2026", "Quad", "")]
    check("a name used again weeks later is two meets", [(m["date"], m.get("start")) for m in
          hs_meets(twice, date(2026, 12, 8), team_keys(twice, "sartell"))],
          [("2026-09-02", "2026-09-01"), ("2026-10-06", None)])
    gym = [row("12/4/2026", "Willmar", "131.58-134", "L", "Bemidji"), row("12/4/2026", "St. Cloud/SRR", "", "", "Bemidji"),
           row("12/4/2026", "Willmar", "134.63-134", "W", "St. Cloud/SRR")]
    check("gymnastics keeps its decimals", [(g["us"], g["them"]) for g in hs_games(gym, date(2026, 12, 8),
                                                                                   team_keys(gym, "sauk-rapids-rice"))],
          [(134.63, 134)])
    clc = {"kind": "meet", "date": "2026-10-31", "name": "Central Lakes Conference Meet"}
    post = [(date(2026, 11, 1), ["Sartell-St. Stephen hosted the Central Lakes Conference Girls' Swimming and Diving "
                                 "Championship. Eleven teams took part.", "Sartell-St. Stephen - 563", "Brainerd - 346",
                                 "ROCORI - 270", "Bemidji - 244", "St. Cloud Tech - 207", "Fergus Falls - 178",
                                 "Detroit Lakes - 158", "Sauk Rapids-Rice - 139", "Alexandria - 102",
                                 "St. Cloud Apollo - 94", "Willmar - 24", "Paul Habstritt, WJON"])]
    check("a standings block: place, the whole field, the score", meet_place(clc, "rocori", "girls", "swim", post),
          {"place": 3, "of": 11, "score": "270"})
    check("no 'eleven teams' line: no 'of'", meet_place(clc, "sartell", "girls", "swim",
          [(post[0][0], [post[0][1][0].replace(" Eleven teams took part.", "")] + post[0][1][1:])])["of"], None)
    check("a boys' meet doesn't take the girls' post", meet_place(clc, "rocori", "boys", "swim", post), None)
    check("another sport's post says nothing", meet_place(clc, "rocori", "girls", "golf", post), None)
    state = {"kind": "meet", "date": "2026-11-07", "name": "Class AA State Cross Country Meet"}
    story = [(date(2026, 11, 8), ["Duffy won the state cross country title.", "In Class AA girls, Rocori finished "
                                  "seventh and Becker eleventh. In boys' Class AA, Annandale finished eleventh.",
                                  "GIRLS' CLASS AA - TEAM", "Northfield-55", "Orono-87", "Byron-120"])]
    check("a sentence's place", meet_place(state, "rocori", "girls", "cross country", story),
          {"place": 7, "of": None, "score": None})
    check("the girls' sentence isn't the boys'", meet_place(state, "rocori", "boys", "cross country", story), None)
    check("a post on the next meet's day is that meet's", meet_place(clc, "rocori", "girls", "swim", post,
                                                                     until=date(2026, 11, 1)), None)
    check("too late a post", meet_place(state, "rocori", "girls", "cross country",
                                        [(date(2026, 11, 12), story[0][1])]), None)

    class Posts(Fake):
        def meet_posts(self, since):
            return story
    out, _ = check_meets([dict(state, place=None, of=None, score=None)], {}, "rocori", "girls", "cross country",
                         Posts(), "2026-08-17")
    check("a meet's place checked by WJON", (out[0]["place"], out[0]["check"]), (7, "wjon"))
    out, _ = check_meets([dict(clc, place=None, of=None, score=None)], {}, "rocori", "girls", "swim", Posts(),
                         "2026-08-17")
    check("nothing found and three days over: none", (out[0]["place"], out[0]["check"]), (None, "none"))
    gap = Posts()
    gap.meet_gap = True
    out, _ = check_meets([dict(clc, place=None, of=None, score=None)], {}, "rocori", "girls", "swim", gap, "2026-08-17")
    check("a post that failed to load: not 'none' yet", out[0].get("check"), None)
    tri = {"kind": "meet", "date": "2026-12-04", "name": "Willmar Triangular"}
    check("a co-op's standings line is the team's", meet_place(tri, "sauk rapids-rice", None, "gymnastics",
          [(date(2026, 12, 5), ["Willmar gymnastics triangular", "St. Cloud/SRR - 134.63", "Willmar - 134",
                                "Bemidji - 131.58"])], coops=COOPS["sauk-rapids-rice"]),
          {"place": 1, "of": None, "score": "134.63"})
    # Bound's meet places (team-pages 08)
    def nuxt(obj):
        flat = []

        def put(x):
            flat.append(None)
            i = len(flat) - 1
            flat[i] = ({k: put(v) for k, v in x.items()} if isinstance(x, dict)
                       else [put(v) for v in x] if isinstance(x, list) else x)
            return i
        put(obj)
        return f'<script id="__NUXT_DATA__">{json.dumps(flat)}</script>'

    def comp(title, when, places, h2h=False, final=True):
        return {"Title": title, "StartDateTime": when, "HeadToHeadFlag": h2h, "FinalFlag": final, "Status": "active",
                "Timezone": "America/Chicago", "TeamDictionary": {str(i): {"IDTeam": t, "Place": p, "Score": sc}
                                                                  for i, (t, p, sc) in enumerate(places)}}
    page = nuxt({"data": {"GET /api/teams/slug/x": {"IDTeam": "us", "CompDictionary": {
        "a": comp("ROCORI Invitational", "2026-09-24T21:15:00Z", [("us", 6, 147), ("b", 1, 30), ("c", 0, 0)]),
        "b": comp("Monticello Invite", "2026-09-12T14:30:00Z", [("us", 0, 0), ("b", 0, 0)], final=False),
        "c": comp("Sartell vs Brainerd", "2026-09-03T23:00:00Z", [("us", 1, 98), ("b", 2, 88)], h2h=True),
        "d": comp("MSHSL State Cross Country Meet ", "2026-11-07T16:00:00Z", [("us", 7, 210), ("b", 3, 99)])}}}})
    got = bound_meets(page)
    check("Bound: placed meets only, 'of' the teams with a score, the local day",
          [(m["date"], m["name"], m["place"], m["of"], m["score"]) for m in got],
          [("2026-09-24", "ROCORI Invitational", 6, 2, "147"), ("2026-11-07", "MSHSL State Cross Country Meet", 7, 2,
                                                                   "210")])
    league = [{"kind": "meet", "date": "2026-09-24", "name": "ROCORI Invite", "round": None, "place": None, "of": None,
               "score": None, "check": "none"}]
    out, clash = with_bound(league, [], got)
    check("Bound fills a league meet, even one WJON marked none, and adds the state meet the league left out",
          [(g["name"], g["place"], g["check"], g["round"]) for g in out],
          [("ROCORI Invite", 6, "bound", None), ("MSHSL State Cross Country Meet", 7, "bound", "State")])
    out, clash = with_bound([dict(league[0], place=5, check="wjon")], [{"date": "2026-11-07"}], got)
    check("Bound beats WJON and says so; a dual's day keeps the dual", ([g["place"] for g in out], len(clash)),
          ([6], 1))
    # The league's results (team-pages 09)
    import zlib
    hytek = (b"1 0 obj<</Filter /FlateDecode>>stream\n" + zlib.compress(
        b"(HY-TEK's MEET MANAGER 8.0 - 3:10 PM  11/20/2026)Tj (2026 MSHSL Girls A Swim - 11/18/2026 to 11/20/2026)Tj "
        b"(Women - Team Rankings - Through Event 12)Tj (1.)Tj (Visitation)Tj (253)Tj (2.)Tj [(Sauk )-3(Rap)]TJ "
        b"(ids-Rice)Tj (77)Tj (2.)Tj (Rocori)Tj (77)Tj (4.)Tj (Sar)Tj (tell St Stephen)Tj (69.5)Tj") + b"endstream")
    text = pdf_text(hytek, ocr=lambda d: 1 / 0)
    check("Hy-Tek's text: days, places with names in pieces, a tie", (meet_days(text), standings(text)),
          ((date(2026, 11, 18), date(2026, 11, 20)), [(1, "Visitation", "253"), (2, "Sauk Rapids-Rice", "77"),
                                                       (2, "Rocori", "77"), (4, "Sartell St Stephen", "69.5")]))
    check("a picture with no Mac to read it", pdf_text(b"%PDF stream\nxx endstream", ocr=lambda d: None), None)
    ocr = """Saturday, November 7, 2026
1 Evie Malec | SR | 123 | Minnetonka
TEAM SCORING SUMMARY | TEAM SCORING SUMMARY (cont'd)
Final Standings | Score | Scoring Order
1 Northfield | 55 | 7-8-9-11-20(34) (41) | 18:57 | 29 Maryn Leary | SO | 909 Orono
2 Rocori | 188 | 19-26-40-46-57(75) (83) | 19:59
3 St. Cloud Cathedra | 201 | 1-2-3
45 Rory Kaldor | SO | 943 | Perham"""
    check("a picture's read: the team heading's places only", standings(ocr),
          [(1, "Northfield", "55"), (2, "Rocori", "188"), (3, "St. Cloud Cathedra", "201")])
    check("a school's names in results", [is_us(n, "St. Cloud Cathedral") for n in ("St. Cloud Cathedra", "St. Cloud")],
          [True, False])
    got = league_places([("State", "u")], lambda u: ocr, "ROCORI", set(), "cross country")
    check("a result outside the season is another season's", league_places(
        [("State", "u")], lambda u: ocr, "ROCORI", set(), "cross country", "2026-11-30", "2027-03-06"), [])
    check("a state place from the league", got, [{"date": "2026-11-07", "first": "2026-11-07", "round": "State",
                                                  "name": "MSHSL State Cross Country Meet", "place": 2, "of": 3,
                                                  "score": "188"}])
    league = [{"kind": "meet", "date": "2026-11-14", "name": "Section 6A Girls Swim Meet", "round": "Section",
               "place": None, "of": None, "score": None, "check": "none"},
              {"kind": "meet", "date": "2026-10-31", "name": "Central Lakes Conference Meet", "round": "Conference",
               "place": 3, "of": 9, "score": "300", "check": "bound"}]
    out, clash = with_league(league, [], got + [
        {"date": "2026-11-14", "first": "2026-11-12", "round": "Section", "name": "x", "place": 1, "of": 10,
         "score": "431"},
        {"date": "2026-10-31", "first": "2026-10-31", "round": "Conference", "name": "x", "place": 4, "of": 9,
         "score": None}])
    check("the league fills the empty section meet, adds the state meet, leaves Bound's place and says so",
          ([(g["name"], g["place"], g["check"]) for g in out], len(clash)),
          ([("Central Lakes Conference Meet", 3, "bound"), ("MSHSL State Cross Country Meet", 2, "mshsl"),
            ("Section 6A Girls Swim Meet", 1, "mshsl")], 1))
    day = sum(map(ord, "k")) % 7  # "k"'s weekday: 2026-12-14 is a Monday (0)
    check("a weekly read on the team's own day, till four weeks after the season",
          [weekly("swim", "2026-11-20", date(2026, 12, 14 + day + w), "k") for w in (0, 1, 7)],
          [True, False, False])
    check("a season's scoring, by the activity names the schools use: a game sport has none",
          [MEETS.get(sport_key(n)[0]) for n in ("Swimming & Diving - Girls", "Nordic Ski Racing - Boys",
                                                "Cross Country (girls)", "Gymnastics - Girls", "Girls Golf",
                                                "Football", "Volleyball (girls)", "Wrestling")],
          ["points", "points", "points", "score", "strokes", None, None, None])
    check("a new meet sport is named in every meet list", (set(SPORT_WORDS) == set(MEETS), set(MEET_NAMES) == set(MEETS)),
          (True, True))
    # Finals against the schedules (team-pages 12): Saint John's at UW-Stevens Point, Dec 12, as it was stored (the
    # home team first, the score not), the same game stored right, and the two schools' hockey game of that day.
    from morning_run import FakeDb
    sju = [{"date": "2026-12-12", "opponent": "UW-Stevens Point", "team_id": "uw-stevens-point", "home": False, "us": 82, "them": 75},
           {"date": "2026-12-05", "opponent": "Hanover College", "team_id": None, "home": True, "us": 90, "them": 60}]
    game = lambda id_, sport, final, **kw: {"id": id_ * 8, "title": f"UW-Stevens Point {sport} vs SJU", "event_date": "2026-12-12",
                                            "sport": sport, "team_ids": ["uw-stevens-point", "saint-johns"], "final_score": final, **kw}

    def finals(events, games=sju, act="Basketball"):
        db = FakeDb(answers={"team_activities?": [{"id": "a1", "team_id": "saint-johns", "name": act, "fielded_by": None, "coop": None}],
                             "team_seasons?": [{"activity_id": "a1", "games": games}, {"activity_id": "a1", "games": []}],
                             "club_events?": events})
        return final_lines(db), db
    got, db = finals([game("a", "Basketball", [82, 75]), game("b", "Basketball", [75, 82]), game("c", "Hockey", [1, 5]),
                      game("d", "Basketball · JV", [60, 50])])
    check("a final the other way round is one line; the right one, another sport's and a JV's are none", got,
          ["Finals: 1 of 2 differ from a school's own schedule (no score changed)",
           "- Final differs: UW-Stevens Point Basketball vs SJU, Sat Dec 12 (aaaaaaaa): the app has saint-johns 75-82, "
           "its own schedule has 82-75, the other way round"])
    check("it reads the newest finals first, and writes nothing",
          (db.writes(), "event_date=gte.2026-12-12&order=event_date.desc" in db.calls[-1][1]), ([], True))
    check("every final agrees: no line", finals([game("b", "Basketball", [75, 82])])[0], [])
    check("another score, not the other way round",
          finals([game("a", "Basketball", [75, 80])])[0][1].endswith("the app has saint-johns 80-75, its own schedule has 82-75"), True)
    twice = sju[:1] + [dict(sju[0], us=3, them=9)]
    check("a doubleheader: either game's score agrees", finals([game("a", "Baseball", [9, 3])], twice, "Baseball")[0], [])
    check("no season read: nothing to say", finals([game("a", "Basketball", [82, 75])], [])[0], [])
    check("finals, and none in a schedule: said, never a clean morning", finals([game("c", "Hockey", [1, 5])])[0],
          ["[morning] finals against schedules: none of 1 finals is in a school's own schedule, so none was checked"])
    broke = type("Db", (), {"rest": lambda *a, **k: 1 / 0})()
    check("a read that breaks is a line", final_lines(broke)[0][:44], "[morning] finals against schedules failed: d")
    print("team_seasons selftest:", "ok" if ok else "FAILED")
    return ok


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--all", action="store_true", help="read every team, due or not")
    ap.add_argument("--high-schools", action="store_true", help="the high schools only")
    ap.add_argument("--checks", type=int, default=OTHER_CHECKS, help="league reads for check 2")
    ap.add_argument("--finals", action="store_true", help="each final that differs from a school's own schedule; reads only")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from db import Db
    if a.finals:
        read, checked, lines = final_check(Db())
        sys.exit(print("\n".join([f"{read} finals read, {checked} checked against the schools' own schedules, {len(lines)} differ"] + lines)))
    for line in (kept_lines(Db(), date.today(), a.dry_run, every=a.all) if not a.high_schools else []) + \
            hs_lines(Db(), date.today(), a.dry_run, every=a.all, budget=a.checks):
        print(line)
