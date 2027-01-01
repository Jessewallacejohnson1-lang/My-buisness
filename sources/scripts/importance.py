#!/usr/bin/env python3
"""
importance.py: how many of the town would make a point of going to an Event, 1 (routine business) to 5 (the whole town
turns out), from two helpers that rate it apart (BP app feed-learns 04; Jesse, 2026-11-22 and 2026-11-25: both Sonnet).

The level goes in club_events.importance: the Town feed's score, the top five, what is live, the board pages. When the
helpers disagree the lower level wins, so a 4 or 5 needs both. Held on top of that, whatever they say: a weekly Event is a 3
at most (town-feed 74), and a City's Event is a 1 only when it is a meeting (from a City, 1 hides it as one). An Event with
no level yet counts as 3 in the feed. Each line also carries `good`, its Place's community value (1 to 5, BP app community-value
06), read from the database for the run and never written here: something good for the Town can rise even when few go.

`prepare` lays out the upcoming Events with no level, the same thing on several dates once, in batches of BATCH for two
helpers each (sources/models/importance.md). `keep`, a step of `morning.py finish`, saves the levels both answered; one either
left out waits for tomorrow. A level once saved is never written again here.

News showing in the Town feed is rated the same way (BP app feed-learns 05; Jesse, 2026-11-29), on its own brief
(sources/models/news-importance.md), the lower level winning. Its helpers also say whether it is must-know, a real alert
(a snow emergency, a boil-water notice, a school closing): only when both say so is it saved as one, and the Town feed
then puts it first for 24 hours from when it went up.

Area news (BP app area-news 02; Jesse, 2026-12-22): a news outlet's story from another town within the Town's miles is
written unseen (`staging`, with its `town`; write_judged.py) and rated here the same way, for a neighbour of the Town. A
level of AREA_LEAST or more, which takes both helpers, publishes it; a lower one goes on the Friends tab's Community tab
alone (`community`, BP app friends 34; Jesse, 2026-12-31), but for a game story, which stays unseen.

  python3 sources/scripts/importance.py prepare
  python3 sources/scripts/importance.py keep --dry-run
  python3 sources/scripts/importance.py news-prepare      the social watch: the News alone
  python3 sources/scripts/importance.py news-keep
  python3 sources/scripts/importance.py --selftest
"""

import argparse
import collections
import json
import re
import shutil
import sys
from datetime import date, datetime, timedelta
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parent))
import registry  # noqa: E402
import run  # noqa: E402
import write_judged  # noqa: E402
from db import DbError  # noqa: E402
from two_checks import agree, record_rest, told  # noqa: E402

BATCH = 40
SAVE = 100  # Events to a save: their ids are in its address
LEVELS = (1, 2, 3, 4, 5)
WEEKLY_MOST, CITY_LEAST = 3, 2
MUST_KNOW_LEAST = 4
AREA_LEAST = 4  # an Area news shows in the Town feed from this level (Jesse, 2026-12-22)
AREA_DAYS = 7   # how long one with no level is still asked: a News's week
LEVEL_Q = "How many of the town would make a point of going, 1 to 5?"  # the question Two-checks keeps with a split
TITLE_MOST = 30  # a Big game's own title (game-card 39)
READINGS = ("importance.jsonl", "importance-2.jsonl")  # the two helpers' answers, in the run's folder
NEWS_READINGS = ("news-importance.jsonl", "news-importance-2.jsonl")


def series_key(r):
    """An Event's Series as private.series_key keys it: its title, any run of spaces, tabs or line breaks as one space, and who puts
    it on, the first of Group, source and poster that is there ('' counts). supabase/tests/series_cases.json holds the two
    to the same answers."""
    title = re.sub(r"[ \t\n\r\f\v\u00a0]+", " ", r.get("title") or "").strip(" ").lower()
    return title, next((r[k] for k in ("club_id", "source_name", "submitted_by") if r.get(k) is not None), "")


def is_weekly(days):
    """A series that comes back every week (a weekly class, bingo night): 3 or more dates over 3 weeks or more, most of
    them a week or less apart. A show's run of nights spans less; a monthly meeting's dates are further apart."""
    days = sorted(set(days))
    if len(days) < 3 or (days[-1] - days[0]).days < 21:
        return False
    gaps = sorted((b - a).days for a, b in zip(days, days[1:]))
    return gaps[len(gaps) // 2] <= 9


def pages(db, path):
    """Every row of a read, in pages: the windows here hold more than one."""
    rows = []
    while True:
        got = db.rest("GET", f"{path}&limit=1000&offset={len(rows)}") or []
        rows += got
        if len(got) < 1000:
            return rows


def weekly_series(db, today):
    """The series with dates every week, from 4 weeks back to the last date listed (BP app town-feed 74): a summer's market is
    weekly in March too."""
    days = collections.defaultdict(list)
    for r in pages(db, "club_events?select=title,club_id,source_name,submitted_by,event_date&status=eq.approved&kind=eq.event"
                       f"&event_date=gte.{today - timedelta(days=28)}&order=id"):
        if r.get("event_date"):
            days[series_key(r)].append(date.fromisoformat(r["event_date"][:10]))
    return {k for k, d in days.items() if is_weekly(d)}


def goods(db):
    """{Place entry id: its community value}, from the private ratings; {} when they can't be read (the morning goes on)."""
    try:
        levels = db.rest("POST", "rpc/place_ratings_now", {}) or {}
        places = pages(db, "places?select=id,entry_id&entry_id=not.is.null&order=id")
    except DbError:
        return {}
    return {p["entry_id"]: levels[p["id"]]["level"] for p in places if (levels.get(p["id"]) or {}).get("level")}


def lay(rows, weeks, good=None, homecomings=()):
    """The Events as the helpers read them, the same thing on several dates once (its other dates are its `same`). A game
    carries the school's own name for it (`occasion`), and `homecoming` when a Homecoming is listed that day at its place."""
    good = good or {}
    things = {}
    for r in rows:
        host = (r.get("clubs") or {}).get("name") or r.get("source_name") or ""
        about = " ".join((r.get("description") or "").split())[:300]
        key = (*series_key(r), host, about)
        if key in things:
            things[key]["same"].append(r["id"])
            continue
        things[key] = {"id": r["id"], "title": r["title"], "host": host, "place": r.get("location") or "", "about": about,
                       "category": r.get("category"), **({"game": True} if (game := write_judged.is_game(r)) else {}),
                       **({"occasion": r["occasion"]} if game and r.get("occasion") else {}),
                       **({"homecoming": True} if game and (str(r.get("event_date"))[:10], r.get("place_entry_id")) in homecomings else {}),
                       **({"weekly": True} if series_key(r) in weeks else {}),
                       **({"city": True} if (r.get("source_name") or "").startswith("City of ") else {}),
                       **({"good": good[r["place_entry_id"]]} if r.get("place_entry_id") in good else {}), "same": []}
    return list(things.values())


def todo(db, today):
    """Approved upcoming Events with no level, but a private Group's and a friends-only one."""
    rows = pages(db, "club_events?select=id,title,location,description,category,sport,occasion,event_date,source_name,club_id,"
                     "submitted_by,place_entry_id,clubs(name,status,private)&status=eq.approved&kind=eq.event&importance=is.null"
                     f"&friends_only=is.false&and={quote(f'(or(event_date.gte.{today},end_at.gte.{today}))')}&order=event_date,id")
    rows = [r for r in rows if not (r.get("clubs") or {}).get("private")]
    return lay(rows, weekly_series(db, today), goods(db), homecomings(db, today)) if rows else []


def homecomings(db, today):
    """{(day, place)} of each Homecoming listed from today: a game there that day is its homecoming game (game-card 39)."""
    rows = db.rest("GET", f"club_events?select=event_date,place_entry_id&status=eq.approved&title=ilike.*homecoming*"
                          f"&event_date=gte.{today}&place_entry_id=not.is.null") or []
    return {(str(r["event_date"])[:10], r["place_entry_id"]) for r in rows}


def news_todo(db, now):
    """Published News the Town feed can still show, with no level yet: one line each."""
    since = quote((now - timedelta(days=30)).isoformat())
    rows = pages(db, "board_items?select=id,title,blurb,category,source_name,published_at,created_at,posted_at,starts_at,ends_on,town"
                     f"&status=eq.published&importance=is.null&category=in.({','.join(sorted(write_judged.NEWS_CATEGORIES))})&published_at=gte.{since}&order=id")
    line = lambda r: {"id": r["id"], "title": r["title"], "host": r.get("source_name") or "",
                      "about": " ".join((r.get("blurb") or "").split())[:300], "category": r["category"],
                      # A deal with an end is no ad that is true on any day (Jesse, 2026-12-29).
                      **({"ends": str(last)} if (last := write_judged.news_last_day(r)) else {}),
                      **({"city": True} if (r.get("source_name") or "").startswith("City of ") else {})}
    # Area news waiting unseen for its level (area-news 02): its line names its town, and the brief rates it for here.
    week = quote((now - timedelta(days=AREA_DAYS)).isoformat())
    area = pages(db, "board_items?select=id,title,blurb,category,source_name,town,team_ids&status=eq.staging&town=not.is.null"
                     f"&importance=is.null&created_at=gte.{week}&order=id")
    # An Area game story is up already (area-news 05): its line names its town too, so it is rated for here.
    return [{**line(r), **({"town": r["town"]} if r.get("town") else {})} for r in rows if write_judged.news_times(r)[1] > now] \
        + [{**line(r), "town": r["town"], **({"game": True} if r.get("team_ids") is not None else {})} for r in area]


def message(events):
    return "".join(json.dumps({k: v for k, v in e.items() if k not in ("same", "game")}, ensure_ascii=False) + "\n" for e in events)


def prepare(run_, now=None, events=True):
    """Lays out the Events and the News with no level; `events` False (the social watch's `news-prepare`): the News
    alone, so a post found in the evening is rated that evening, not the next morning."""
    folder = run_.folder / "importance"
    for name in (*READINGS, *NEWS_READINGS):  # an earlier prepare's answers
        (run_.folder / name).unlink(missing_ok=True)
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    if events:
        try:
            events = todo(run_.db, run_.today)
        except DbError as e:  # the morning goes on without levels
            (folder / "skipped.txt").write_text(why := f"[importance] skipped: {' '.join(str(e).split())[:150]}")
            return print(why)
        (folder / "events.json").write_text(json.dumps(events, indent=1, ensure_ascii=False))
        for i in range(0, len(events), BATCH):
            (folder / f"batch-{i // BATCH + 1}.txt").write_text(message(events[i:i + BATCH]))
        print(f"[importance] {sum(1 + len(e['same']) for e in events)} Events to rate in {len(events)} lines, "
              f"{len(list(folder.glob('batch-*.txt')))} batches ({folder})")
    try:
        news = news_todo(run_.db, now or datetime.now(write_judged.LOCAL))
    except DbError as e:  # no column yet: the Events still go on
        return print(f"[importance] News skipped: {' '.join(str(e).split())[:150]}")
    (folder / "news.json").write_text(json.dumps(news, indent=1, ensure_ascii=False))
    for i in range(0, len(news), BATCH):
        (folder / f"news-batch-{i // BATCH + 1}.txt").write_text(message(news[i:i + BATCH]))
    print(f"[importance] {len(news)} News to rate, {len(list(folder.glob('news-batch-*.txt')))} batches")
    if events:  # the morning's re-rate (feed-learns 08): the cards whose signals changed
        import importance_moves
        importance_moves.prepare(run_, now)


def answers_in(text):
    """A helper's JSON lines, {Event id: level}; a line that isn't one is skipped."""
    out = {}
    for ln in text.splitlines():
        try:
            a = json.loads(ln.strip().strip(","))
        except ValueError:
            continue
        if isinstance(a, dict) and isinstance(a.get("id"), str) and type(a.get("importance")) is int and a["importance"] in LEVELS:
            out[a["id"]] = a["importance"]
    return out


def titles_in(text):
    """A helper's Big game titles, {Event id: title}: a short name it gave beside the level (game-card 39)."""
    out = {}
    for ln in text.splitlines():
        try:
            a = json.loads(ln.strip().strip(","))
        except ValueError:
            continue
        if isinstance(a, dict) and isinstance(a.get("id"), str) and isinstance(a.get("title"), str) and a["title"].strip():
            out[a["id"]] = " ".join(a["title"].split())[:TITLE_MOST]
    return out


def big_titles(events, by_id, folder):
    """{Event id: title} for each Big game (a game both helpers rated 4 or more) the school gave no name: the first helper's
    title, else the second's; its other dates too."""
    said = [titles_in(f.read_text() if f.exists() else "") for f in (folder / n for n in READINGS)]
    out = {}
    for e in events:
        title = said[0].get(e["id"]) or said[1].get(e["id"])
        if e.get("game") and not e.get("occasion") and title and by_id.get(e["id"], 0) >= 4:
            out.update({i: title for i in (e["id"], *e["same"])})
    return out


def news_answers_in(text):
    """A News helper's JSON lines, {News id: (level, must-know)}; a line without both is skipped."""
    out = {}
    for ln in text.splitlines():
        try:
            a = json.loads(ln.strip().strip(","))
        except ValueError:
            continue
        if (isinstance(a, dict) and isinstance(a.get("id"), str) and type(a.get("importance")) is int
                and a["importance"] in LEVELS and type(a.get("must_know")) is bool):
            out[a["id"]] = (a["importance"], a["must_know"])
    return out


def decide_news(news, first, second, record=None):
    """{News id: (level, must-know)}: the lower level (Two-checks' `lower`), and must-know only when both helpers say so
    (`both`), then a 4 at least (the brief's rule 3: a level 1 would reach only followers). One either left out waits.
    `record` gets each settle's split row."""
    out = {}
    for n in news:
        i = n["id"]
        if i in first and i in second:
            level = agree(LEVEL_Q, i, told(first[i][0], second[i][0]), settle="lower", agent="news importance", record=record)
            must = agree("Must everyone in town know it?", i, told(first[i][1], second[i][1]), agent="news must-know",
                         record=record)
            out[i] = (max(level, MUST_KNOW_LEAST) if must else level, must)
    return out


def held(level, event, meeting=True):
    """A level within what always holds: weekly at most WEEKLY_MOST, a City's at least CITY_LEAST unless it's a meeting."""
    if event.get("weekly"):
        level = min(level, WEEKLY_MOST)
    return max(level, CITY_LEAST) if event.get("city") and not meeting else level


def is_meeting(row):
    """A City's Event the tagger calls a meeting; None while it hasn't read it."""
    if not row or not row.get("interests_tagged_at"):
        return None
    return "town_meetings" in (row.get("interests") or []) or "meeting" in (row.get("what") or "").lower()


def decide(events, first, second, city=None, record=None):
    """{Event id: level}, each line's other dates too: the lower of the two helpers' levels, held. `city`: the City's Events as
    the tagger left them, by id; without it (before they are tagged) a City's 1 stands. A line either helper left out isn't
    there, nor is a City's 1 the tagger hasn't read: both wait. The lower level is Two-checks' `lower`; `record` gets each
    settle's split row."""
    out = {}
    for e in events:
        if e["id"] not in first or e["id"] not in second:
            continue
        level = agree(LEVEL_Q, e["id"], told(first[e["id"]], second[e["id"]]), settle="lower", agent="importance",
                      record=record)
        meeting = True
        if city is not None and e.get("city") and level < CITY_LEAST:
            meeting = is_meeting(city.get(e["id"]))
            if meeting is None:
                continue
        out.update({i: held(level, e, meeting) for i in (e["id"], *e["same"])})
    return out


def agreement(events, first, second):
    """(lines both rated, lines they rated the same)."""
    both = [e["id"] for e in events if e["id"] in first and e["id"] in second]
    return len(both), sum(first[i] == second[i] for i in both)


def readings(folder):
    return [answers_in(f.read_text() if f.exists() else "") for f in (folder / n for n in READINGS)]


def given(folder):
    f = folder / "importance" / "events.json"
    return json.loads(f.read_text()) if f.exists() else []


def levels(folder):
    """The levels this morning's helpers gave, before they are saved, for the day's standouts."""
    return decide(given(folder), *readings(folder))


def news_readings(folder):
    return [news_answers_in(f.read_text() if f.exists() else "") for f in (folder / n for n in NEWS_READINGS)]


def news_given(folder):
    f = folder / "importance" / "news.json"
    return json.loads(f.read_text()) if f.exists() else []


def save_news(db, by_id):
    """Writes each News's level and must-know, a News that has a level already left alone."""
    for pair in sorted(set(by_id.values())):
        ids = sorted(i for i, v in by_id.items() if v == pair)
        for at in range(0, len(ids), SAVE):
            db.rest("PATCH", f"board_items?id=in.({','.join(ids[at:at + SAVE])})&importance=is.null",
                    {"importance": pair[0], "must_know": pair[1]}, prefer="return=minimal")


def publish_area(db, ids, now=None, status="published"):
    """Puts each Area news that reached its level in the Town feed, from now, or (status "community") one under it on the
    Community tab alone (BP app friends 34); one already out of `staging` is left alone."""
    at = (now or datetime.now(write_judged.LOCAL)).isoformat()
    for i in range(0, len(ids), SAVE):
        db.rest("PATCH", f"board_items?id=in.({','.join(ids[i:i + SAVE])})&status=eq.staging",
                {"status": status, "published_at": at}, prefer="return=minimal")


def area_lines(news, by_id):
    """The report's Area news count (area-news 02): how many of the rated stories went in the Town feed, each named, and
    how many on Community alone."""
    rated = [n for n in news if n.get("town") and n["id"] in by_id]
    shown = [n for n in rated if by_id[n["id"]][0] >= AREA_LEAST]
    games = sum(1 for n in rated if n not in shown and n.get("game"))
    return [f"- Area news: {len(shown)} in the Town feed (level {AREA_LEAST} or 5), {len(rated) - len(shown) - games} on Community only"
            + (f", {games} game stories left out" if games else ""),
            *(f"- Area news in: {n['title']} ({n['host']}, {n['town']}), level {by_id[n['id']][0]}" for n in shown)] if rated else []


def news_lines(run_, dry_run):
    news = news_given(run_.folder)
    if not news:
        return []
    first, second = news_readings(run_.folder)
    splits = []
    by_id = decide_news(news, first, second, splits.append)
    if not dry_run:
        save_news(run_.db, by_id)
        area = [n for n in news if n.get("town") and n["id"] in by_id]
        publish_area(run_.db, sorted(n["id"] for n in area if by_id[n["id"]][0] >= AREA_LEAST))
        publish_area(run_.db, sorted(n["id"] for n in area if by_id[n["id"]][0] < AREA_LEAST and not n.get("game")), status="community")
        record_rest(run_.db, splits)
    n = collections.Counter(v[0] for v in by_id.values())
    both = [i for i in (x["id"] for x in news) if i in first and i in second]
    same = sum(first[i][0] == second[i][0] for i in both)
    title = {x["id"]: x["title"] for x in news}
    must = [i for i, v in by_id.items() if v[1]]
    return [f"[importance] rated {len(by_id)} News (5/4/3/2/1: {'/'.join(str(n[v]) for v in reversed(LEVELS))}); the helpers "
            f"agreed on {same} of {len(both)}" + (f" ({same / len(both):.0%})" if both else "")
            + f", {len(news) - len(by_id)} wait for tomorrow; must-know: {len(must)}" + (" (dry run: nothing written)" if dry_run else ""),
            *(f"- must-know: {title[i]}" for i in must), *area_lines(news, by_id)]


def save(db, by_id):
    """Writes the levels, an Event that has one already left alone."""
    for level in LEVELS:
        ids = sorted(i for i, n in by_id.items() if n == level)
        for at in range(0, len(ids), SAVE):
            db.rest("PATCH", f"club_events?id=in.({','.join(ids[at:at + SAVE])})&importance=is.null", {"importance": level},
                    prefer="return=minimal")


def keep(run_, dry_run=False):
    """Saves the levels, then the morning's moves; its report lines. Anything that breaks is one line."""
    import importance_moves
    try:
        lines = kept_lines(run_, dry_run)
    except Exception as e:
        lines = [f"[morning] importance failed: {' '.join(str(e).split())[:200]}"]
    return lines + importance_moves.keep(run_, dry_run)


def kept_lines(run_, dry_run):
    skipped = run_.folder / "importance" / "skipped.txt"
    if skipped.exists():
        return [skipped.read_text()]
    events = given(run_.folder)
    if not events and not news_given(run_.folder):
        return []
    done = run_.part(f"importance/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    if not events:
        lines = news_lines(run_, dry_run)
        done.save(lines)
        return lines
    first, second = readings(run_.folder)
    cities = [e["id"] for e in events if e.get("city")]
    rows = run_.db.rest("GET", f"club_events?select=id,interests,interests_tagged_at,what&id=in.({','.join(cities)})") or [] if cities else []
    splits = []
    by_id = decide(events, first, second, {r["id"]: r for r in rows}, splits.append)
    titles = big_titles(events, by_id, run_.folder)
    if not dry_run:
        save(run_.db, by_id)
        record_rest(run_.db, splits)
        for i, title in titles.items():  # never over the school's own name for it
            run_.db.rest("PATCH", f"club_events?id=eq.{i}&occasion=is.null", {"occasion": title}, prefer="return=minimal")
    n = collections.Counter(by_id.values())
    both, same = agreement(events, first, second)
    lines = [f"[importance] rated {len(by_id)} Events (5/4/3/2/1: {'/'.join(str(n[v]) for v in reversed(LEVELS))}); the helpers "
             f"agreed on {same} of {both} lines" + (f" ({same / both:.0%})" if both else "")
             + f", {sum(e['id'] not in by_id for e in events)} wait for tomorrow" + (" (dry run: nothing written)" if dry_run else "")]
    lines += [f"- {e['title']}: {by_id[e['id']]}" + (f" ({titles[e['id']]})" if e["id"] in titles else "")
              for e in events if by_id.get(e["id"], 0) >= 4]
    lines += news_lines(run_, dry_run)
    done.save(lines)
    return lines


def selftest():
    from morning_run import FakeDb, Run
    import tempfile
    checks = []
    ok = lambda good, why: checks.append((bool(good), why))

    far = FakeDb(answers={"club_events?": [{"title": "Market", "source_name": "Farm", "event_date": f"2027-05-{n:02}"} for n in (1, 8, 15, 22)]})
    ok(weekly_series(far, date(2026, 11, 17)) == {("market", "Farm")} and "event_date=lte" not in far.calls[0][1], "a summer's market is weekly in November")
    cases = json.loads((Path(__file__).resolve().parents[2] / "supabase/tests/series_cases.json").read_text())["cases"]
    wrong = [c["why"] for c in cases if "|".join(series_key(c)) != c["key"]]
    ok(not wrong, f"the Series key is the database's (private.series_key, supabase/tests/series_cases.json): {wrong}")
    d = lambda *off: [date(2026, 11, 1) + timedelta(days=o) for o in off]
    ok(is_weekly(d(0, 7, 14, 21)) and is_weekly(d(0, 3, 7, 10, 14, 17, 21, 24)) and not is_weekly(d(0, 1, 7, 8))
       and not is_weekly(d(0, 28, 56)) and not is_weekly(d(0, 7, 14)), "weekly: 3 dates or more over 3 weeks, a week apart")

    ev = lambda i, **more: {"id": i, "title": i, "same": [], **more}
    events = [ev("a"), ev("b"), ev("c", same=["c2"]), ev("w", weekly=True), ev("d"), ev("e")]
    first = {"a": 4, "b": 5, "c": 2, "w": 5, "d": 3}
    second = {"a": 5, "b": 5, "c": 3, "w": 4, "e": 3}
    rows = []
    got = decide(events, first, second, record=rows.append)
    ok(got == {"a": 4, "b": 5, "c": 2, "c2": 2, "w": 3},
       f"the lower level wins, a 5 needs both, weekly holds at 3, other dates too, one left out waits: {got}")
    ok([(r["agent"], r["item"], r["settle"], r["verdict"], r["split"]) for r in rows]
       == [("importance", "a", "lower", 4, True), ("importance", "b", "lower", 5, False), ("importance", "c", "lower", 2, True),
           ("importance", "w", "lower", 4, True)], f"settled by Two-checks' lower, each split kept: {rows}")
    ok(agreement(events, first, second) == (4, 1), "agreement is on the lines both rated")
    city = [ev("Pilates Class", city=True), ev("EDA", city=True), ev("Board Game Night", city=True), ev("Late", city=True), ev("Mass")]
    ones, row = {e["id"]: 1 for e in city}, lambda *i, what="": {"interests": list(i), "interests_tagged_at": "x", "what": what}
    tagged = {"Pilates Class": row("health"), "EDA": row("town_meetings"), "Board Game Night": row("games", what="Game night"),
              "Late": {"interests": None, "interests_tagged_at": None}}
    ok(decide(city, ones, ones, tagged) == {"Pilates Class": 2, "EDA": 1, "Board Game Night": 2, "Mass": 1},
       "a City's own class is never a 1, its meeting is; one the tagger hasn't read waits; another host's 1 stays")
    ok(decide(city, ones, ones) == {i: 1 for i in ones}, "before the tags are in, a City's 1 stands for the standouts")
    ok(answers_in('{"id": "a", "importance": 4}\nprose\n{"id": "b", "importance": 6}\n{"id": "c", "importance": true}\n'
                  '{"id": "d", "importance": "3"}\n{"id": "e"},\n{"id": "f", "importance": 1},') == {"a": 4, "f": 1},
       "only a whole level from 1 to 5 is an answer")

    row = lambda i, title, day, **more: {"id": i, "title": title, "event_date": day, "source_name": "Sal's", "club_id": None,
                                         "submitted_by": None, "clubs": None, "description": " Win\n meat ", **more}
    raffle = [row(f"r{n}", "Meat Raffle", f"2026-11-{7 * n:02}", place_entry_id="sals") for n in range(1, 5)]
    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={"club_events?select=id,title": [
            raffle[2], raffle[3], row("s", "Secret", "2026-11-18", clubs={"name": "Hush", "private": True}),
            row("p", "Pilates Class", "2026-11-19", source_name="City of St. Joseph")],
            "club_events?select=title,club_id": raffle, "club_events?select=id,interests": [{"id": "p", "interests": ["health"], "interests_tagged_at": "x"}],
            "rpc/place_ratings_now": {"P1": {"level": 4}, "P2": {"level": 2}}, "places?": [{"id": "P1", "entry_id": "sals"}, {"id": "P3", "entry_id": "x"}]})
        r = Run(Path(tmp), date(2026, 11, 17), db)
        prepare(r)
        laid = given(r.folder)
        ok([(e["id"], e["same"], e.get("weekly"), e.get("city")) for e in laid] == [("r3", ["r4"], True, None), ("p", [], None, True)],
           f"one line for the same thing on two dates, weekly and city marked, a private Group's left out: {laid}")
        ok([e.get("good") for e in laid] == [4, None] and '"good": 4' in (r.folder / "importance/batch-1.txt").read_text(),
           f"a line carries its Place's community value, none without a rated Place: {laid}")
        ok('"same"' not in (r.folder / "importance/batch-1.txt").read_text() and "importance=is.null" in db.calls[0][1]
           and "friends_only=is.false" in db.calls[0][1], "the helpers never see the other dates; only Events with no level")
        ok(keep(r, dry_run=True)[0].startswith("[importance] rated 0 Events") and not db.writes("club_events"), "no answers, nothing rated")
        (r.folder / READINGS[0]).write_text('{"id": "r3", "importance": 4}\n{"id": "p", "importance": 1}\n')
        (r.folder / READINGS[1]).write_text('{"id": "r3", "importance": 4}\n{"id": "p", "importance": 1}\n')
        ok(levels(r.folder) == {"r3": 3, "r4": 3, "p": 1}, "the standouts read the levels before they are saved")
        lines = keep(r)
        w = db.writes("club_events")
        ok([(c[1], c[2]) for c in w] == [("club_events?id=in.(p)&importance=is.null", {"importance": 2}),
                                         ("club_events?id=in.(r3,r4)&importance=is.null", {"importance": 3})],
           f"a save per level, never over a level it has: {w}")
        ok("(5/4/3/2/1: 0/0/2/1/0)" in lines[0] and "2 of 2 lines (100%)" in lines[0] and keep(r) == lines
           and len(db.writes("club_events")) == 2, f"a finish run again neither writes nor counts twice: {lines}")
        ok(sorted(x["item"] for c in db.calls if c[1] == "rpc/record_two_check_splits" for x in c[2]["p_rows"]) == ["p", "r3"],
           "the splits are sent with the levels, once")

    # Big games (game-card 39): a game says the school's name for it and its homecoming; a 4 or 5 keeps a helper's title.
    g = lambda i, **more: {"id": i, "title": i, "source_name": "Bound", "club_id": None, "submitted_by": None, "clubs": None,
                           "sport": "Football", "team_ids": ["sartell", "tech"], "event_date": "2027-09-24", **more}
    laid = lay([g("hc", place_entry_id="sartell-hs"), g("ncaa", occasion="NCAA Third Round"), g("plain"),
                {**g("talk"), "sport": None, "team_ids": None, "place_entry_id": "sartell-hs"}], set(), homecomings={("2027-09-24", "sartell-hs")})
    ok([(e["id"], e.get("occasion"), e.get("homecoming")) for e in laid]
       == [("hc", None, True), ("ncaa", "NCAA Third Round", None), ("plain", None, None), ("talk", None, None)],
       f"a game carries its occasion and its homecoming, nothing else does: {laid}")
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / READINGS[0]).write_text('{"id": "hc", "importance": 5, "title": " Sartell   Homecoming "}\n'
                                             '{"id": "ncaa", "importance": 5, "title": "Playoff"}\n{"id": "plain", "importance": 3, "title": "Game"}\n')
        (Path(tmp) / READINGS[1]).write_text('{"id": "hc", "importance": 4}\n{"id": "talk", "importance": 4, "title": "x"}\n')
        events = [dict(e, same=["hc2"] if e["id"] == "hc" else []) for e in laid]
        got = big_titles(events, {"hc": 4, "hc2": 4, "ncaa": 5, "plain": 3, "talk": 4}, Path(tmp))
        ok(got == {"hc": "Sartell Homecoming", "hc2": "Sartell Homecoming"},
           f"a title only for a game rated 4 or more with no name of its school's, its other dates too: {got}")
    ok(titles_in('{"id": "a", "importance": 4, "title": "' + "x" * 50 + '"}\n{"id": "b", "title": " "}') == {"a": "x" * TITLE_MOST},
       "a title is cut to its most, an empty one is none")

    # News (feed-learns 05): the lower level wins, must-know needs both helpers, one left out waits.
    news = [{"id": i, "title": i} for i in ("snow", "deal", "late", "one", "low")]
    first = {"snow": (4, True), "deal": (3, False), "one": (3, True), "low": (1, True)}
    second = {"snow": (5, True), "deal": (2, False), "late": (3, False), "one": (3, False), "low": (5, True)}
    rows = []
    ok(decide_news(news, first, second, rows.append) == {"snow": (4, True), "deal": (2, False), "one": (3, False), "low": (4, True)},
       f"News: the lower level, must-know only from both: {decide_news(news, first, second)}")
    ok([(r["agent"], r["item"], r["settle"]) for r in rows if r["split"]]
       == [("news importance", "snow", "lower"), ("news importance", "deal", "lower"), ("news must-know", "one", "both"),
           ("news importance", "low", "lower")], f"News: the level by lower, must-know by both, each split kept: {rows}")
    ok(news_answers_in('{"id": "a", "importance": 4, "must_know": true}\n{"id": "b", "importance": 4}\n'
                       '{"id": "c", "importance": 4, "must_know": "yes"}\n{"id": "d", "importance": 0, "must_know": false}') == {"a": (4, True)},
       "a News answer needs a level and a yes or no")
    with tempfile.TemporaryDirectory() as tmp:
        item = lambda i, at, **more: {"id": i, "title": i, "blurb": " Roads\n closed ", "category": "announcement",
                                      "source_name": "City of St. Joseph", "published_at": at, "created_at": at, **more}
        now = datetime(2026, 11, 29, 8, 0, tzinfo=write_judged.LOCAL)
        area = lambda i, town: {k: v for k, v in item(i, None, town=town, source_name="WJON").items() if k != "published_at"}
        db = FakeDb(answers={"board_items?": lambda m, path, b: [area("costco", "St. Cloud"), {**area("cafe", "Foley"), "team_ids": None}, area("wait", "Rice"),
                                                              {**area("mat", "Foley"), "team_ids": []}]
                             if "status=eq.staging" in path else [item("snow", "2026-11-29T06:00:00-06:00", ends_on="2026-11-30"), item("gone", "2026-11-10T06:00:00-06:00")]})
        r = Run(Path(tmp), date(2026, 11, 29), db)
        prepare(r, now)
        laid = news_given(r.folder)
        read = next(c[1] for c in db.calls if c[1].startswith("board_items?"))
        ok([n["id"] for n in laid] == ["snow", "costco", "cafe", "wait", "mat"] and laid[0]["city"] and laid[0]["about"] == "Roads closed"
           and "importance=is.null" in read and "status=eq.published" in read,
           f"only News still showing and with no level is laid out, then the Area news waiting unseen: {laid}")
        ok([(n.get("town"), "city" in n) for n in laid] == [(None, True), ("St. Cloud", False), ("Foley", False), ("Rice", False), ("Foley", False)],
           f"an Area news's line names its town: {laid}")
        ok([n.get("ends") for n in laid] == ["2026-11-30", None, None, None, None], f"a News with a last day says it: {laid}")
        ok((r.folder / "importance/news-batch-1.txt").exists(), "News has batches of its own")
        calls = len(db.calls)
        prepare(r, now, events=False)
        ok(not (r.folder / "importance/events.json").exists() and news_given(r.folder) == laid
           and not any(c[1].startswith("club_events") for c in db.calls[calls:]),
           "the social watch's prepare lays out the News alone and reads no Events")
        both = ('{"id": "snow", "importance": 4, "must_know": true}\n{"id": "costco", "importance": %d, "must_know": false}\n'
                '{"id": "cafe", "importance": 2, "must_know": false}\n{"id": "mat", "importance": 2, "must_know": false}\n')
        ok('"game"' not in (r.folder / "importance/news-batch-1.txt").read_text(), "a helper isn't told which line is a game story")
        (r.folder / NEWS_READINGS[0]).write_text(both % 4)
        (r.folder / NEWS_READINGS[1]).write_text(both % 5)
        lines = keep(r)
        w = db.writes("board_items")
        ok([(c[1], c[2]) for c in w[:3]] == [("board_items?id=in.(cafe,mat)&importance=is.null", {"importance": 2, "must_know": False}),
                                             ("board_items?id=in.(costco)&importance=is.null", {"importance": 4, "must_know": False}),
                                             ("board_items?id=in.(snow)&importance=is.null", {"importance": 4, "must_know": True})],
           f"News saved with its must-know, never over a level it has: {w}")
        ok(len(w) == 5 and w[4][1] == "board_items?id=in.(cafe)&status=eq.staging" and w[4][2]["status"] == "community"
           and w[4][2]["published_at"], f"one under the bar goes on Community alone, a game story nowhere: {w}")
        ok(w[3][1] == "board_items?id=in.(costco)&status=eq.staging" and w[3][2]["status"] == "published"
           and w[3][2]["published_at"], f"an Area news at level 4 goes in the Town feed; one not yet rated stays unseen: {w}")
        ok("rated 4 News" in lines[0] and "must-know: 1" in lines[0] and lines[1] == "- must-know: snow" and keep(r) == lines
           and len(db.writes("board_items")) == 5, f"the report names each must-know; a second finish writes nothing: {lines}")
        ok(lines[2:4] == ["- Area news: 1 in the Town feed (level 4 or 5), 1 on Community only, 1 game stories left out",
                          "- Area news in: costco (WJON, St. Cloud), level 4"], f"the report counts the day's Area news: {lines}")
        ok([x["agent"] for c in db.calls if c[1] == "rpc/record_two_check_splits" for x in c[2]["p_rows"]]
           == ["news importance", "news must-know"] * 4, "the News's splits are sent with its levels")

    with tempfile.TemporaryDirectory() as tmp:
        class Down:
            def rest(self, *a, **k):
                raise DbError("GET", "club_events", 400, "column club_events.importance does not exist")
        r = Run(Path(tmp), date(2026, 11, 17), Down())
        ok(goods(Down()) == {}, "no ratings to read: the lines go without `good`")
        prepare(r)
        ok(keep(r)[0].startswith("[importance] skipped: "), "no column yet: the morning goes on, and says so")

    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep", "news-prepare", "news-keep"])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from morning_run import Run
    from read_events import LOCAL
    r = Run(registry.find_root() / ".runs" / "morning", datetime.now(LOCAL).date(), run.Supabase())
    if a.step in ("prepare", "news-prepare"):
        prepare(r, events=a.step == "prepare")
    elif a.step in ("keep", "news-keep"):  # the same: a News-only prepare left no Events to save
        print("\n".join(keep(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
