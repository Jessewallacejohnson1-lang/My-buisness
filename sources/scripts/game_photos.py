#!/usr/bin/env python3
"""game_photos.py: a game's action photo (BP app docs/plans/game-card, ticket 41; Jesse, 2026-11-30: "always get a real
photo of a live action shot of the team playing recent is better so check before the games mainly for college highschools
will be limited. i want a agents job to judge and make the right calls").

Our team (the one around St. Joseph, else the host) gets one photo per sport, shown on every game it plays in it: on the
Town card, filling it, and at the top of the game's page with its credit (supabase/migrations/*_game_action_photos.sql,
private.event_game). The morning looks the day before each Saint John's or Saint Ben's game, and before a high school's
Big game (both importance helpers at 4 or 5), for a newer one.

  prepare [--days N]  lays out, for each team and sport with a game in the next N days (1: tomorrow), the photos found
                      in .runs/morning/game-photos/batch.txt: the newest game stories' lead photos on the school's
                      athletics site (gojohnnies.com, gobennies.com: their athletics departments said yes to reading both
                      sites, 2026-10-25, and Jesse, 2026-11-30, that it covers photos; their robots.txt keeps bots off
                      pictures, so these two are read by name, 30 s apart as their Crawl-delay asks), the athletics
                      accounts' Facebook and Instagram posts the social watch's Apify runs already read (nothing new
                      billed), and the app's own sport scenes from The Record and St. Cloud LIVE of that school's sport.
  keep [--dry-run]    two helpers (sources/models/game-photo.md) each answered alone; a photo goes live only where both
                      said yes, the newest of those, when it is newer than the one live. Every team and sport looked
                      at is a line for the morning report, with both helpers' words.

A photo taken down (place_photos status 'retired') never comes back: the same page or file is skipped.
"""
import argparse, hashlib, io, json, re, sys, urllib.parse, urllib.request
from datetime import date, datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402  (the polite fetch)
from batch import json_lines  # noqa: E402
from db import DbError  # noqa: E402
from two_checks import agree, record_rest, told  # noqa: E402

COLLEGES = {  # team id: (athletics site, credit, the gender of every sport it plays, its accounts' entry in the social list)
    "saint-johns": ("https://gojohnnies.com", "Saint John's Athletics", "boys", "activities-athletic-sju"),
    "saint-benedict": ("https://gobennies.com", "Saint Ben's Athletics", "girls", "activities-athletic-csb"),
}
# The sports a game between two teams is played in, as private.event_subject names them, and the words that find them.
# Only those it names, or the photo never reaches its game; the spring five since game-card 43.
SPORTS = {"hockey": r"hockey", "basketball": r"basketball", "wrestling": r"wrestl", "swimming": r"swim|diving",
          "volleyball": r"volleyball", "football": r"football", "soccer": r"soccer", "baseball": r"baseball",
          "softball": r"softball", "lacrosse": r"lacrosse", "tennis": r"tennis", "golf": r"golf"}
GIRLS = re.compile(r"\b(girls|women|womens|women's|lady|ladies)\b")
BOYS = re.compile(r"\b(boys|men|mens|men's)\b")
BIG = 4             # a high school's game is looked at only as a Big game: both importance helpers at 4 or more
MAX_WANTS = 6       # teams and sports looked at a morning; each site read is 30 s, a page and up to SITE_STORIES photos
SITE_STORIES = 3    # the newest game stories with a photo, per team and sport
SOCIAL_POSTS = 4    # the newest posts naming the sport, per team and sport
SCENES = 2          # the app's own scenes, per team and sport
LOOKBACK = timedelta(days=15)  # the social watch's runs read back this far (its weekly list reads every 7 days)
LONG_SIDE = 1600    # px a photo is kept at for the helpers; save_picture makes the app's copy
READINGS = ("game-photos.jsonl", "game-photos-2.jsonl")


# --- Which teams and sports -----------------------------------------------------------------------------------------

def subject(sport):
    s = (sport or "").lower()
    return next((k for k, words in SPORTS.items() if re.search(words, s)), None)


def gender(sport, team):
    """private.event_gender's answer from the sport's words, else the school's (Saint John's men, Saint Ben's women)."""
    s = (sport or "").lower()
    return "girls" if GIRLS.search(s) else "boys" if BOYS.search(s) else COLLEGES.get(team, (None,) * 3)[2]


def ours(team_ids, local):
    """private.event_game's our team: the one team around St. Joseph, else the host."""
    mine = [t for t in team_ids if t in local]
    return mine[0] if len(mine) == 1 else team_ids[0]


def wants(games, local, names):
    """Each team and sport to look at, once, soonest game first: our team's in a Saint John's or Saint Ben's game, or
    in a Big game. `games` are club_events rows (sport, team_ids, importance, event_date, title)."""
    out = {}
    for g in sorted(games, key=lambda g: g["event_date"]):
        ids = g.get("team_ids") or []
        if len(ids) != 2 or not any(t in local for t in ids):
            continue
        team, what = ours(ids, local), subject(g.get("sport"))
        if not what or (team not in COLLEGES and (g.get("importance") or 0) < BIG):
            continue
        sex = gender(g.get("sport"), team)
        key = (team, what, sex)
        if key not in out:
            out[key] = {"team": team, "name": names.get(team, team), "subjects": [s for s in (what, sex) if s],
                        "sport": re.sub(r"#\d+\s*", "", g["sport"]), "game": g.get("title"),
                        "day": g["event_date"]}  # "#15 Hockey": a ranking, not the sport
    return list(out.values())


# --- Where photos are found ------------------------------------------------------------------------------------------

def site_path(what, sex):
    plain = what in ("football", "baseball", "softball")
    return f"/sports/{what if plain else ('womens-' if sex == 'girls' else 'mens-') + ('ice-hockey' if what == 'hockey' else what)}"


def stories(page, base):
    """A SIDEARM sport page's game stories with a lead photo, newest first: the page carries each game as JSON, its
    `story` with `image_source`, `url`, `title` and `content_date`."""
    out, seen, dec = [], set(), json.JSONDecoder()
    for m in re.finditer(r'"story":\{', page):
        try:
            s, _ = dec.raw_decode(page, m.end() - 1)
        except ValueError:
            continue
        img, url, when = s.get("image_source"), s.get("url"), s.get("content_date")
        if not (img and url and when) or url in seen:
            continue
        seen.add(url)
        out.append({"from": urllib.parse.urlsplit(base).netloc, "page": urllib.parse.urljoin(base, url),
                    "image": urllib.parse.urljoin(base, img), "date": when[:10], "words": s.get("title") or ""})
    return sorted(out, key=lambda c: c["date"], reverse=True)


def from_site(want, fetch=run.fetch):
    base, credit = COLLEGES[want["team"]][:2]
    status, page = fetch(base + site_path(*want["subjects"][:2]), owner_allows=True)
    if status != 200:
        raise RuntimeError(f"its sport page answered {status}")
    return [{**c, "credit": credit} for c in stories(page, base)[:SITE_STORIES]]


def from_social(want, posts):
    """The athletics accounts' posts naming the sport, newest first. `posts` are the social watch's Apify rows, each
    with the list's `entry_id` of its page (social_posts)."""
    entry = COLLEGES.get(want["team"], (None,) * 4)[3]
    words = re.compile(SPORTS[want["subjects"][0]], re.I)
    out = []
    for p in posts:
        if p["entry_id"] != entry or not words.search(p["words"]):
            continue
        out.append({**p, "credit": COLLEGES[want["team"]][1]})
    return sorted(out, key=lambda c: c["date"], reverse=True)[:SOCIAL_POSTS]


def social_posts(since, entries):
    """The posts the social watch's Apify runs read since `since` from the pages of `entries`, as candidates. Reading a
    finished run's rows bills nothing. [] where Apify can't be reached: the site and the scenes still count."""
    import social
    pages = {social.canon(p["url"]): p for p in social.all_pages(social.find_root())
             if p.get("entry_id") in entries}
    out = []
    for name, task in social.by_name("/actor-tasks").items():
        if not name.startswith(("bp-busy-", "bp-weekly-")) or not name.endswith(("facebook", "instagram")):
            continue
        kind = name.rsplit("-", 1)[1]
        for r in social.api("GET", f"/actor-tasks/{task['id']}/runs?desc=true&limit=60")["data"]["items"]:
            ended = r.get("finishedAt")
            if r["status"] != "SUCCEEDED" or not ended or datetime.fromisoformat(ended.replace("Z", "+00:00")) < since:
                continue
            for row in social.items(r["defaultDatasetId"]):
                page = pages.get(social.src_of(row))
                pics = social.picture_urls(kind, row, most=1)
                stamp = social.posted_at(row.get("time") or row.get("timestamp"))
                if not page or not pics or not stamp:
                    continue
                out.append({"from": f"{page['name']} on {kind.title()}", "entry_id": page["entry_id"], "cdn": True,
                            "page": row.get("url") or page["url"], "image": pics[0]["url"], "date": stamp[:10],
                            "words": ((row.get("text") if kind == "facebook" else row.get("caption")) or "")[:400]})
    return out


def from_scenes(want, db):
    """The app's own sport scenes of this sport and gender (The Record, St. Cloud LIVE), of this school's teams."""
    school = {"saint-johns": "sju", "saint-benedict": "csb"}.get(want["team"], want["team"])
    rows = db.rest("GET", "place_photos?select=url,source_url,description,added_at&kind=eq.scene&status=eq.live"
                          f"&subjects=cs.{{{','.join(want['subjects'][:1])}}}&entry_id=ilike.*{urllib.parse.quote(school)}*")
    host = lambda u: urllib.parse.urlsplit(u).netloc.removeprefix("www.")
    names = {"csbsjurecord.com": "The Record", "stcloudlive.com": "St. Cloud LIVE"}
    return [{"from": names.get(host(r["source_url"]), host(r["source_url"])), "page": r["source_url"], "image": r["url"],
             "date": r["added_at"][:10], "words": r.get("description") or "", "credit": names.get(host(r["source_url"]))}
            for r in rows if host(r["source_url"]) in names][:SCENES]


def image(url, dest, owner_allows=False):
    """One photo to dest as a JPEG, its long side at most LONG_SIDE, in its polite turn."""
    from PIL import Image, ImageOps
    with run.polite_turn(url, owner_allows=owner_allows, refused="robots.txt disallows"):
        with run._open(urllib.request.Request(url, headers={"User-Agent": run.UA})) as r:
            data = r.read(15_000_000)
    im = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
    im.thumbnail((LONG_SIDE, LONG_SIDE))
    im.save(dest, "JPEG", quality=88)
    return im.size


# --- The two steps --------------------------------------------------------------------------------------------------

def prepare(folder, db, today, days=1, site=from_site, social=None, scenes=from_scenes, grab=image, stop=None):
    """Lays out the photos found for each team and sport for the two helpers. Stops looking at the part's `stop` (the
    sites' 30 s apart add up): the rest wait for another morning, their live photos still up."""
    for name in READINGS:  # an earlier prepare's answers: its keys were other photos
        (folder.parent / name).unlink(missing_ok=True)
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    folder.mkdir(parents=True, exist_ok=True)
    teams = db.rest("GET", "teams?select=id,name,short_name,local")
    local = {t["id"] for t in teams if t.get("local")}
    names = {t["id"]: t.get("name") or t["id"] for t in teams}
    games = db.rest("GET", "club_events?select=title,sport,team_ids,importance,event_date&status=eq.approved"
                           f"&cancelled_at=is.null&sport=not.is.null&event_date=gte.{today + timedelta(days=1)}"
                           f"&event_date=lte.{today + timedelta(days=days)}&order=event_date")
    todo = wants(games, local, names)
    todo, later = todo[:MAX_WANTS], max(len(todo) - MAX_WANTS, 0)
    live = db.rest("GET", "place_photos?select=id,entry_id,subjects,source_url,url,status,added_at&kind=eq.action")
    if social is None:
        try:
            posts = social_posts(datetime.now().astimezone() - LOOKBACK, {c[3] for c in COLLEGES.values()})
        except Exception as e:  # Apify off or unreachable: a line, and the site and scenes still count
            print(f"[game photos] Apify's posts not read: {' '.join(str(e).split())[:160]}")
            posts = []
        social = lambda w: from_social(w, posts)
    found, missed = [], []
    for n, w in enumerate(todo):
        if run.late(stop):
            later += len(todo) - n
            break
        mine = [r for r in live if r["entry_id"] == f"team-{w['team']}" and r["subjects"] == w["subjects"]]
        refused = {r["source_url"] for r in mine if r["status"] == "retired"} | {r["url"] for r in mine if r["status"] == "retired"}
        now = next((r for r in mine if r["status"] == "live"), None)
        cands, why = [], []
        for where, look in (("site", lambda: site(w) if w["team"] in COLLEGES else []), ("posts", lambda: social(w)),
                            ("scenes", lambda: scenes(w, db))):
            try:
                cands += look()
            except Exception as e:  # a site that won't answer: tried again another morning
                why.append(f"{where}: {' '.join(str(e).split())[:100]}")
        cands = [c for c in cands if c["page"] not in refused and c["image"] not in refused
                 and not (now and c["page"] == now["source_url"])]
        kept = []
        for c in cands:
            key = f"p{sum(len(f['photos']) for f in found) + len(kept) + 1}"
            dest = folder / f"{key}.jpg"
            try:
                if c.get("cdn"):  # a post's picture on Meta's servers, fetched as the social watch fetches it
                    import place_photos
                    import social as meta
                    meta.fetch_picture(c["image"], dest, place_photos.LONG_SIDE)
                else:
                    grab(c["image"], dest, owner_allows=urllib.parse.urlsplit(c["image"]).netloc in
                         {urllib.parse.urlsplit(s[0]).netloc for s in COLLEGES.values()})
            except Exception as e:
                why.append(f"{c['image'][:80]} wouldn't download ({' '.join(str(e).split())[:60]})")
                continue
            kept.append({**c, "key": key, "file": str(dest)})
        if kept:
            found.append({**w, "photos": kept, "now": now and {"id": now["id"], "since": now["added_at"][:10]}})
        else:
            missed.append({**w, "why": "; ".join(why) or "no photo found"})
    lines = ["Each photo is a file: open it with the Read tool. Judge each against its team and sport, today being "
             f"{today:%A, %B} {today.day}, {today.year}.", ""]
    for f in found:
        for c in f["photos"]:
            lines.append(json.dumps({"photo": c["key"], "file": c["file"], "team": f["name"], "sport": f["sport"],
                                     "gender": f["subjects"][1] if len(f["subjects"]) > 1 else None, "from": c["from"],
                                     "dated": c["date"], "words": c["words"]}, ensure_ascii=False))
    if found:
        (folder / "batch.txt").write_text("\n".join(lines) + "\n")
    (folder / "found.json.new").write_text(json.dumps({"today": str(today), "found": found, "missed": missed,
                                                      "later": max(later, 0)}, indent=1, ensure_ascii=False))
    (folder / "found.json.new").replace(folder / "found.json")  # whole or not at all
    print(f"[game photos] {sum(len(f['photos']) for f in found)} photos to judge for {len(found)} teams and sports, "
          f"{len(missed)} with none" + (f", {later} for another morning" if later > 0 else "")
          + (f" ({folder / 'batch.txt'})" if found else ""))
    return found


def answers_in(text):
    return {a["photo"]: a for a in json_lines(text) if isinstance(a.get("photo"), str)}


def keep(run_, dry_run=False):
    """Each team and sport's newest photo both helpers said yes to goes live, when newer than its live one. Kept as the
    step's lines, so a finish run again neither writes nor reports twice; anything that breaks is one line."""
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[morning] game photos failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run_, dry_run):
    folder = run_.folder / "game-photos"
    if not (folder / "found.json").exists():
        return []
    done = run_.part(f"game-photos/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    found = json.loads((folder / "found.json").read_text())
    readings = [answers_in(f.read_text() if f.exists() else "") for f in (run_.folder / n for n in READINGS)]
    said = lambda c: [r.get(c["key"]) or {} for r in readings]
    splits = []  # Two-checks' `both`: a photo goes live only when each helper, alone, said yes
    yes = lambda c: agree("Does it show this team playing?", c["key"], told(*(a.get("answer", "") for a in said(c))),
                          agent="game photos", record=splits.append)
    lines = []
    for f in found["found"]:
        what = f"{f['name']} {f['sport']}" + (f" ({f['subjects'][1]})" if len(f["subjects"]) > 1 else "")
        both = sorted((c for c in f["photos"] if yes(c)), key=lambda c: c["date"], reverse=True)
        if not both:
            no = [f"{c['from']} {c['date']}: " + " / ".join(a.get("why") or a.get("answer") or "no answer" for a in said(c))
                  for c in f["photos"]]
            lines.append(f"- No action photo for {what}: no photo had both yeses ({'; '.join(no)[:600]})")
            continue
        c = both[0]
        if f.get("now") and c["date"] <= f["now"]["since"]:
            lines.append(f"- Action photo kept for {what}: none newer than the live one ({f['now']['since']})")
            continue
        why = " / ".join(a.get("why", "") for a in said(c))
        saved = "<its id>"
        if not dry_run:
            from PIL import Image
            import place_photos
            old = f["now"]["id"] if f.get("now") else None
            back = lambda: run_.db.rest("POST", "rpc/set_action_photo", {"p_id": old, "p_status": "live"})
            if old:  # one live per team and sport: the old one steps down first
                place_photos.retire(run_.db, [old], "game photos", f"a newer one both helpers said yes to ({c['page']})"[:200])
            try:
                rows = place_photos.save_picture(run_.db, Image.open(c["file"]), "action", c["page"], town=run_.town,
                                                 entry_id=f"team-{f['team']}", credit=c.get("credit"),
                                                 subjects=f["subjects"], description=c["words"][:300] or None,
                                                 proposed_by="game photos", name=f["subjects"][0])
            except Exception:  # the old photo goes back up: a failed save never leaves the team with none
                if old:
                    back()
                raise
            if not rows:  # the same file is there already, live or taken down: never saved again
                if old:
                    back()
                lines.append(f"- Action photo for {what} not saved: the same file is already there, live or taken down")
                continue
            from urllib.parse import quote
            got = run_.db.rest("GET", f"place_photos?select=id&url=eq.{quote(rows[0]['url'], safe='')}")
            saved = got[0]["id"] if got else saved  # save_picture writes return=minimal: its id read back
        lines.append(f"- Action photo live: {what}, {c['from']} {c['date']} ({c['page']}), credit "
                     f"\"{c.get('credit') or c['from']}\"; both helpers said yes: {why[:400]}. Wrong? "
                     f"`python3 sources/scripts/place_photos.py retire {saved} \"<why>\"`"
                     + (" (dry run: nothing written)" if dry_run else ""))
    lines += [f"- No action photo for {m['name']} {m['sport']}: {m['why']}" for m in found["missed"]]
    if found.get("later"):
        lines.append(f"- Action photos: {found['later']} more teams and sports, looked at another morning")
    if not dry_run:
        record_rest(run_.db, splits)
    done.save(lines)
    return lines


# --- Self-test ------------------------------------------------------------------------------------------------------

def selftest():
    checks = []
    ok = lambda cond, why: checks.append((bool(cond), why))
    local = {"saint-johns", "saint-benedict", "sartell", "sauk-rapids-rice"}
    ok(subject("#15 Hockey") == "hockey" and subject("Girls Basketball") == "basketball", "the sport from its words")
    ok(gender("Basketball", "saint-johns") == "boys" and gender("Hockey", "saint-benedict") == "girls",
       "a college's gender from the school")
    ok(gender("Girls Basketball", "sartell") == "girls" and gender("Basketball", "sartell") is None, "a high school's from its words")
    ok(ours(["st-scholastica", "saint-benedict"], local) == "saint-benedict", "our team when away")
    ok(ours(["sartell", "sauk-rapids-rice"], local) == "sartell", "the host when both are ours")
    games = [{"title": "a", "sport": "Basketball", "team_ids": ["saint-johns", "hamline"], "importance": 3, "event_date": "2026-12-03"},
             {"title": "b", "sport": "Basketball", "team_ids": ["saint-johns", "st-olaf"], "importance": 3, "event_date": "2026-12-05"},
             {"title": "c", "sport": "Girls Basketball", "team_ids": ["sartell", "sauk-rapids-rice"], "importance": 3, "event_date": "2026-12-04"},
             {"title": "d", "sport": "Football", "team_ids": ["sartell", "tech"], "importance": 5, "event_date": "2026-12-04"},
             {"title": "e", "sport": "Bingo", "team_ids": ["saint-johns", "x"], "importance": 3, "event_date": "2026-12-04"}]
    w = wants(games, local, {})
    ok([(x["team"], x["subjects"]) for x in w] == [("saint-johns", ["basketball", "boys"]), ("sartell", ["football"])],
       "one look per team and sport; a high school only for a Big game; no sport, no look")
    ok(site_path("hockey", "girls") == "/sports/womens-ice-hockey" and site_path("football", "boys") == "/sports/football",
       "the athletics site's sport page")
    ok(subject("Baseball") == "baseball" and subject("Softball") == "softball" and site_path("baseball", "boys") == "/sports/baseball"
       and site_path("softball", "girls") == "/sports/softball" and site_path("golf", "girls") == "/sports/womens-golf",
       "the spring sports and their pages (game-card 43)")
    page = ('x"story":{"title":"Johnnies Win","image_source":"/images/2026/11/14/a.jpg","url":"/news/2026/11/14/a.aspx",'
            '"content_date":"2026-11-15T01:00:12"} y"story":{"title":"No photo","image_source":null,"url":"/news/b.aspx",'
            '"content_date":"2026-11-20T01:00"} z"story":{"title":"Older","image_source":"/images/c.jpg","url":"/news/c.aspx",'
            '"content_date":"2026-11-01T01:00"}')
    s = stories(page, "https://gojohnnies.com")
    ok([c["words"] for c in s] == ["Johnnies Win", "Older"] and s[0]["image"] == "https://gojohnnies.com/images/2026/11/14/a.jpg",
       "a story's lead photo, newest first; a story with none is left out")
    posts = [{"entry_id": "activities-athletic-sju", "words": "Johnnie hockey sweeps", "date": "2026-11-30", "page": "p1", "image": "i1", "from": "x"},
             {"entry_id": "activities-athletic-sju", "words": "Basketball tonight", "date": "2026-12-01", "page": "p2", "image": "i2", "from": "x"},
             {"entry_id": "activities-athletic-csb", "words": "hockey", "date": "2026-12-01", "page": "p3", "image": "i3", "from": "x"}]
    ok([p["page"] for p in from_social({"team": "saint-johns", "subjects": ["hockey", "boys"]}, posts)] == ["p1"],
       "a post of the school's own accounts naming the sport")

    # keep: both yeses, the newest; one no keeps it out; a live one as new stays
    import tempfile
    from morning_run import Run, FakeDb
    from PIL import Image
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "game-photos"
        folder.mkdir()
        for k in ("p1", "p2", "p3", "p4"):
            Image.new("RGB", (40, 30), "red").save(folder / f"{k}.jpg")
        f = lambda k, d: {"key": k, "file": str(folder / f"{k}.jpg"), "page": f"https://gojohnnies.com/{k}", "image": "i",
                          "date": d, "words": k, "from": "gojohnnies.com", "credit": "Saint John's Athletics"}
        (folder / "found.json").write_text(json.dumps({"found": [
            {"team": "saint-johns", "name": "Saint John's", "sport": "Basketball", "subjects": ["basketball", "boys"],
             "photos": [f("p1", "2026-11-14"), f("p2", "2026-11-28")], "now": None},
            {"team": "saint-johns", "name": "Saint John's", "sport": "Hockey", "subjects": ["hockey", "boys"],
             "photos": [f("p3", "2026-11-10")], "now": {"id": 9, "since": "2026-11-20"}},
            {"team": "saint-johns", "name": "Saint John's", "sport": "Football", "subjects": ["football"],
             "photos": [f("p4", "2026-11-28")], "now": {"id": 7, "since": "2026-10-01"}}], "missed": [], "later": 0}))
        (Path(tmp) / READINGS[0]).write_text('{"photo":"p1","answer":"yes","why":"a"}\n{"photo":"p2","answer":"yes","why":"b"}\n'
                                             '{"photo":"p3","answer":"yes","why":"c"}\n{"photo":"p4","answer":"yes","why":"d"}\n')
        (Path(tmp) / READINGS[1]).write_text('{"photo":"p1","answer":"yes","why":"a2"}\n{"photo":"p2","answer":"no","why":"crowd"}\n'
                                             '{"photo":"p3","answer":"yes","why":"c2"}\n{"photo":"p4","answer":"yes","why":"d2"}\n')
        db = FakeDb()
        db.url = "https://db"
        db.storage_put = lambda *a, **k: None
        lines = keep(Run(tmp, date(2026, 12, 2), db))
        posted = [c[2] for c in db.calls if c[0] == "POST" and c[1] == "place_photos"]
        ok(len(posted) == 2 and posted[0][0]["source_url"].endswith("/p1") and posted[0][0]["entry_id"] == "team-saint-johns"
           and posted[0][0]["subjects"] == ["basketball", "boys"] and posted[0][0]["kind"] == "action",
           "only the photo both said yes to goes live, as the team's action photo")
        ok(any("Action photo live: Saint John's Basketball" in ln and "a / a2" in ln and "place_photos.py retire " in ln
               for ln in lines), "the report gives both helpers' words, and its Wrong? names the take-down (retire)")
        ok(any("none newer than the live one" in ln for ln in lines)
           and [(c[2]["p_ids"], c[2]["p_by"]) for c in db.calls if "retire_pictures" in c[1]] == [([7], "game photos")]
           and not any("set_action_photo" in c[1] for c in db.calls),
           "an older photo leaves the live one up; a newer one retires it")
        ok([(x["item"], x["split"]) for c in db.calls if c[1] == "rpc/record_two_check_splits" for x in c[2]["p_rows"]]
           == [("p1", False), ("p2", True), ("p3", False), ("p4", False)], "each photo settled by Two-checks' both, its split kept")
        ok(keep(Run(tmp, date(2026, 12, 2), db)) == lines and len([c for c in db.calls if c[0] == "POST"]) == 4,
           "a finish run again writes nothing twice")

    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep"])
    ap.add_argument("--days", type=int, default=1, help="look at games this many days ahead (the morning: 1, tomorrow)")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from registry import find_root
    from morning_run import Run
    from read_events import LOCAL
    r = Run(find_root() / ".runs" / "morning", datetime.now(LOCAL).date(), run.Supabase())
    if a.step == "prepare":
        prepare(r.folder / "game-photos", r.db, r.today, a.days, stop=r.stop)
    elif a.step == "keep":
        print("\n".join(keep(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
