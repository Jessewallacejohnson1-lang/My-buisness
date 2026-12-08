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
so a quiet sport costs nothing. A player hidden at a school's or a parent's ask stays hidden (hidden is never sent).

Six high schools' teams come from Bound, the league's site, one page a team (BOUND, team-pages 03): the record and
games the morning after a varsity game of that sport, never live, and each kid as first initial and last name.

  python3 sources/scripts/team_seasons.py --selftest
  python3 sources/scripts/team_seasons.py --dry-run [--all]     read now and print, writing nothing
"""
import argparse, html, json, re, sys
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
    rows = [{"team_id": team, "activity_id": activity, "season": name, "uni": p["uni"], "name": n,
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
    return f"{first[:1]}. {last}" if first and last else last or first


def bound_team(page, tabs):
    """A Bound stats page as (record, games, players) for its team, players by our name: {"uni", "pos", "stats"}."""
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
    players, names = {}, {}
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
            name = names.get(row["AthleteId"])
            if not name:
                name = short_name(first, last)
                if name in players:
                    # ponytail: two players one short name (sisters): the second is left out until Jesse picks a way
                    # to tell them apart that keeps the first-initial rule.
                    continue
                names[row["AthleteId"]] = name
            cells = {abbr.get(m["MetricId"]): str(m.get("ValueDisplay", "")) for m in row.get("MetricItems") or []}
            line = {}
            for c in cols:
                theirs, ours, part = (c, c, None) if isinstance(c, str) else (*c, None)[:3]
                v = cells.get(theirs)
                if v is not None:
                    line[ours] = re.split(r"[/-]", v)[part] if part is not None and re.search(r"[/-]", v[1:]) else v
            uni = a.get("JerseyNumberHome") or p.get("JerseyNumberHome")
            pl = players.setdefault(name, {"uni": uni if re.fullmatch(r"\d{1,3}", uni or "") else None,
                                           "pos": a.get("PositionDisplay") or None, "stats": {}})
            pl["stats"][tab] = line
    return (team.get("Wins", 0), team.get("Losses", 0), team.get("Ties", 0)), sorted(games, key=lambda g: g["date"]), \
        players


def read_bound(team, activity, school, slug, sport, today, teams, fetch=run.fetch):
    """One high school team's season and players as rows for the two tables; (None, []) out of its season."""
    name = season(sport, today)
    year = school_year(sport, name)
    if year != school_year("football", season("football", today)):
        return None, []  # last spring's season needs a sign-in; this sport's next one hasn't started
    url = f"{BOUND}/{school}/{slug}/v/stats/{year}"
    (w, l, t), games, players = bound_team(fetch(url, headers={"User-Agent": BOUND_UA})[1], BOUND_TABS[sport])
    if not games and not players and not (w or l or t):
        return None, []
    games = [{**g, "team_id": team_id(g["opponent"], teams)} for g in games]
    season_row = {"team_id": team, "activity_id": activity, "season": name, "wins": w, "losses": l, "ties": t,
                  "conf_name": None, "conf_wins": None, "conf_losses": None, "conf_ties": None, "games": games,
                  "tabs": tab_rows(BOUND_TABS[sport]), "live": False, "source_url": url,
                  "read_at": today.isoformat() + "T12:00:00Z"}
    rows = [{"team_id": team, "activity_id": activity, "season": name, "uni": p["uni"], "pos": p["pos"], "name": n,
             "stats": p["stats"], "source_url": url} for n, p in players.items()]
    return season_row, rows


def keep(run_, dry_run=False):
    """The morning's step: each due team read and written, one line each; anything that breaks is one line."""
    try:
        done = run_.part(f"team-seasons{'-dry-run' if dry_run else ''}.json")
        if done.saved is not None:
            return done.saved
        lines = kept_lines(run_.db, run_.today, dry_run)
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
    lines = []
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
        if not dry_run:
            db.rest("POST", "team_seasons?on_conflict=team_id,activity_id,season", season_row,
                    prefer="resolution=merge-duplicates,return=minimal")
            if rows:  # hidden is never sent, so a hidden player stays hidden
                db.rest("POST", "player_season_stats?on_conflict=team_id,activity_id,season,name", rows,
                        prefer="resolution=merge-duplicates,return=minimal")
        r = season_row
        conf = f", {r['conf_wins']}-{r['conf_losses']} {r['conf_name']}" if r["conf_name"] else ""
        lines.append(f"- Team season for {what} {r['season']}: {r['wins']}-{r['losses']}"
                     f"{'-' + str(r['ties']) if r['ties'] else ''}{conf}, {len(r['games'])} games, {len(rows)} players")
    return lines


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


def bound_page():
    """A small Bound stats page, its data packed the way Nuxt packs it (each value an index into one list)."""
    def side(team, name, score, home):
        return {"IDTeam": team, "Name": name, "Score": score, "HomeFlag": home}
    game = {"FinalFlag": True, "HeadToHeadFlag": True, "Status": "active", "ExhibitionFlag": False,
            "StartDateTime": "2026-09-05T00:00:00.000Z", "Timezone": "America/Chicago",
            "TeamDictionary": {"a": side("us", "Sauk Rapids-Rice", 21, False), "b": side("m", "Monticello", 14, True)}}
    data = {"GET /api/teams/slug/mn/fb/2026-27/saukrapidsrice/v": {
        "IDTeam": "us", "Wins": 1, "Losses": 0, "Ties": 0,
        "CompDictionary": {"g1": game, "g2": {**game, "ExhibitionFlag": True}, "g3": {**game, "FinalFlag": False}},
        "AthleteDictionary": {"z": {"FirstName": "Aiden", "LastName": "Zimmer"},
                              "z2": {"FirstName": "Alex", "LastName": "Zimmer"}}},
        "POST /api/teams/us/stats {}": [{"Title": "Passing", "HeaderItems": [
            {"MetricId": "m1", "Abbr": "C/ATT"}, {"MetricId": "m2", "Abbr": "YDS"}, {"MetricId": "m3", "Abbr": "TDS"}],
            "Rows": [{"CompetitorType": "athlete", "AthleteId": "z",
                      "AthleteData": {"FullName": "Aiden Zimmer", "JerseyNumberHome": "9", "PositionDisplay": "QB/DB"},
                      "MetricItems": [{"MetricId": "m1", "ValueDisplay": "96/165"},
                                      {"MetricId": "m2", "ValueDisplay": "1402"}, {"MetricId": "m3", "ValueDisplay": "7"}]},
                     {"CompetitorType": "athlete", "AthleteId": "z2", "AthleteData": {"JerseyNumberHome": "12"},
                      "MetricItems": []}]}]}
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
    b = bound_team(bound_page(), BOUND_TABS["football"])
    check("Bound's record and games: the scrimmage and the game not played left out, the date in Minnesota",
          b[:2], ((1, 0, 0), [{"date": "2026-09-04", "opponent": "Monticello", "round": None, "home": False,
                               "us": 21, "them": 14}]))
    check("Bound's lines: C/ATT split, renamed, by our short name", b[2]["A. Zimmer"],
          {"uni": "9", "pos": "QB/DB", "stats": {"Passing": {"CMP": "96", "ATT": "165", "YDS": "1402", "TD": "7"}}})
    check("two players one short name: the second waits", sorted(b[2]), ["A. Zimmer"])
    print("team_seasons selftest:", "ok" if ok else "FAILED")
    return ok


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--all", action="store_true", help="read every team, due or not")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from db import Db
    for line in kept_lines(Db(), date.today(), a.dry_run, every=a.all):
        print(line)
