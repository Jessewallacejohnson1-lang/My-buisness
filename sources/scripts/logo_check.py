#!/usr/bin/env python3
"""
logo_check.py: the morning looks at every logo the app shows (BP app logo-cutouts 11; Jesse, 2026-12-27: "why didn't we
automate this").

team_logos.py and place_logos.py find a logo for a team or place that has none, and until this step nobody looked at a
logo again once it was there: Dodge County showed another school's comet and a tint shop a theme's stock arrow.

`prepare`, a morning step: at most MAX logos, the new and changed ones first (no row in logo_looks for that name and
file), then the ones looked at longest ago, AGAIN days or more. Each file is downloaded; one that is gone is a report
line. A logo Jesse has settled, or an Owner set, is left alone. They go on sheets of PER_SHEET for two helpers
(sources/models/logo-check.md; its eval is check_logos.py).

`keep`, a step of `morning.py finish`: acts only on what both helpers say (Two-checks, `same`):
- wrong, a place's: it comes off and its source is refused, so place_logos.py looks for the right one the next morning;
- wrong, a team's: it stays, as a team with no logo hides its games, and team_logos.py looks for its own the next morning
  (its school's page showing the same one settles it as right: Rogers' big cat, though they are the Royals);
- cut: it stays, and the same two look for a whole file to put in its place;
- a Town card's (no finder makes those): a report line.
A place's and a Town card's logo is also held beside its owner's own file, kept in place-sources: one that lost the white
they drew is a report line (`white_gone`; Joetown's disc was cut out for five weeks and three looks missed it, BP app
logo-cutouts 12).
Every team looked at also gets its card's color set from its logo when none of the logo's colors is near it: a logo
changed by hand left Anoka-Hennepin's Mustang on a blue card. Each look is kept in logo_looks.

  python3 sources/scripts/logo_check.py prepare
  python3 sources/scripts/logo_check.py keep --dry-run
  python3 sources/scripts/logo_check.py --selftest
"""

import argparse, colorsys, io, json, sys, urllib.error, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402
import place_logos  # noqa: E402  (key_of, row_filter, website)
from batch import json_lines  # noqa: E402
from db import DbError, every_row  # noqa: E402
from two_checks import agree, record_rest, told  # noqa: E402

MAX = 24        # logos a morning: about 510 are live, so each is seen about once a month
PER_SHEET = 6
AGAIN = 30      # days before a logo is looked at again
TILE = 300
NEAR = 25       # degrees of hue: a card's color this close to one of its logo's is that logo's
READINGS = ("logo-check.jsonl", "logo-check-2.jsonl")
ANSWERS = ("ok", "wrong", "cut", "unsure")
q = lambda v: "'" + str(v).replace("'", "''") + "'"  # noqa: E731


# --- What the app shows ---------------------------------------------------------------------------------------------

def team_facts(t):
    """What tells a team's logo from another's when it has no words: its nickname (its row's, else the league's, kept
    with the team logo eval for 96 teams) and the other names it goes by ("University of Olivet" explains UO)."""
    known = {x["id"]: x.get("nickname") for x in
             json.loads((Path(__file__).resolve().parents[1] / "evals" / "team-logos" / "right.json").read_text())}
    return {"nickname": t.get("nickname") or known.get(t["id"]), "other_names": t.get("aliases") or None}


def live(db):
    """Every logo the app shows: [{shows, name, kind, url, row, ...}]. An Owner's own logo is theirs, left out."""
    out = []
    for p in every_row(db, "places?select=place_id,entry_id,name,category,links,search_logo,logo_url,owner_set"
                           "&closed_at=is.null&order=entry_id"):
        url = (p.get("search_logo") or {}).get("url") or p.get("logo_url")
        if url and "logo" not in (p.get("owner_set") or []):
            out.append({"shows": f"place:{p['entry_id']}", "name": p["name"], "kind": "place", "url": url, "row": p,
                        "about": p.get("category"), "website": place_logos.website(p)})
    for t in every_row(db, "teams?select=id,name,logo_url,color,colors,nickname,aliases&logo_url=not.is.null&order=id"):
        out.append({"shows": f"team:{t['id']}", "name": t["name"], "kind": "team", "url": t["logo_url"], "row": t,
                    "about": "a school's or club's sports team", **team_facts(t),
                    "co_op": "-" in t["name"] and "its name may join several schools" or None})
    names = {p["shows"][6:]: p["name"] for p in out if p["kind"] == "place"}
    for c in every_row(db, "place_photos?select=id,entry_id,url&kind=eq.logo&status=eq.live&order=id"):
        out.append({"shows": f"card:{c['entry_id']}", "kind": "card", "url": c["url"], "row": c,
                    "name": names.get(c["entry_id"]) or c["entry_id"].replace("-", " "),
                    "about": "a group, a college office or an event series; its name's words can be out of order"})
    # A school's or the City's own page, which the onboarding schools step shows: fixed by a chat, as a card is
    for c in every_row(db, "town_pages?select=slug,name,kind,picture&picture_kind=eq.logo&picture=not.is.null&order=slug"):
        out.append({"shows": f"card:page-{c['slug']}", "name": c["name"], "kind": "card", "url": c["picture"],
                    "row": {**c, "entry_id": f"page-{c['slug']}"}, "about": c["kind"]})
    return out


def due(logos, looks, today, most=MAX):
    """New or changed first, then the ones looked at longest ago; and how many more are due."""
    seen = {(k["shows"], k["url"]): k for k in looks}
    day = lambda g: (seen.get((g["shows"], g["url"])) or {}).get("looked_on") or ""
    old = str(today - timedelta(AGAIN))
    rows = [g for g in logos if day(g) <= old and not (seen.get((g["shows"], g["url"])) or {}).get("settled")]
    rows.sort(key=lambda g: (day(g), g["shows"]))
    return rows[:most], max(0, len(rows) - most)


def to_replace(db, kind, today, verdicts="wrong,cut"):
    """{shows: url} of the logos of this kind a better file is looked for: both helpers called them wrong or cut, and
    no finder has tried in AGAIN days. team_logos.py and place_logos.py ask."""
    rows = db.rest("GET", f"logo_looks?select=shows,url,tried_on&verdict=in.({verdicts})&settled=is.false"
                          f"&shows=like.{kind}:*") or []
    return {r["shows"]: r["url"] for r in rows if not r.get("tried_on")
            or date.fromisoformat(r["tried_on"]) <= today - timedelta(AGAIN)}


def tried(db, shows, url, today):
    db.rest("PATCH", f"logo_looks?shows=eq.{urllib.parse.quote(shows)}&url=eq.{urllib.parse.quote(url, safe='')}",
            {"tried_on": str(today)}, prefer="return=minimal")


def confirmed(db, shows, url):
    """The school's own page shows this very logo: it is right whatever the helpers made of it, and never asked again."""
    db.rest("PATCH", f"logo_looks?shows=eq.{urllib.parse.quote(shows)}&url=eq.{urllib.parse.quote(url, safe='')}",
            {"verdict": "ok", "settled": True, "why": "its own page shows the same logo"}, prefer="return=minimal")


def called_wrong(db, shows, url):
    """Did both helpers call this very file wrong for this name before? Then no finder puts it back."""
    return bool(db.rest("GET", f"logo_looks?select=url&shows=eq.{urllib.parse.quote(shows)}"
                               f"&url=eq.{urllib.parse.quote(url)}&verdict=eq.wrong"))


# --- prepare --------------------------------------------------------------------------------------------------------

def fetch(url):
    """A logo's bytes from our own Storage; None when it is gone. Anything else raises: looked at tomorrow."""
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": run.UA}), timeout=30) as r:
            return r.read()
    except urllib.error.HTTPError as e:
        if e.code in (400, 404, 410):  # Storage answers 400 for a file it doesn't have
            return None
        raise


def sheet(logos, folder, n):
    """Sheet n: each logo on grey under its key and name; and batch-n.txt, what the helpers read with it."""
    from PIL import Image, ImageDraw
    import place_photos
    cols, rows = min(len(logos), 3), (len(logos) + 2) // 3
    im = Image.new("RGB", (cols * TILE + 20, rows * (TILE + 50) + 10), "white")
    d, f, path = ImageDraw.Draw(im), place_photos.font(20), folder / f"sheet-{n}.png"
    lines = [f"Sheet: {path}", ""]
    for i, g in enumerate(logos):
        x, y = (i % 3) * TILE + 10, (i // 3) * (TILE + 50) + 10
        place_photos.label(d, (x, y), f"{g['key']} · {g['name']}", f, TILE - 12)
        d.rectangle([x, y + 30, x + TILE - 12, y + TILE + 18], fill=(214, 214, 214))
        pic = Image.open(g["file"]).convert("RGBA")
        pic.thumbnail((TILE - 36, TILE - 36))
        im.paste(pic, (x + (TILE - 12 - pic.width) // 2, y + 30 + (TILE - 12 - pic.height) // 2), pic)
        lines.append(json.dumps({"logo": g["key"], "name": g["name"], "kind": g["kind"],
                                 **{k: g[k] for k in ("about", "website", "nickname", "other_names", "co_op") if g.get(k)}}, ensure_ascii=False))
    im.save(path)
    (folder / f"batch-{n}.txt").write_text("\n".join(lines) + "\n")


def lay_out(logos, folder, get=fetch):
    """Downloads the logos and lays them on sheets. Returns (laid out, gone, unread)."""
    from PIL import Image
    def one(g):
        try:
            return get(g["url"])
        except Exception as e:  # our store didn't answer: another morning
            return e
    with ThreadPoolExecutor(8) as pool:
        got = list(pool.map(one, logos))
    good, gone, unread = [], [], 0
    for g, data in zip(logos, got):
        if data is None:
            gone.append(g)
            continue
        try:
            if isinstance(data, Exception):
                raise data
            im = Image.open(io.BytesIO(data)).convert("RGBA")
        except Exception:
            unread += 1
            continue
        g = {**g, "key": f"l{len(good) + 1}", "file": str(folder / f"l{len(good) + 1}.png")}
        im.save(g["file"])
        good.append(g)
    for i in range(0, len(good), PER_SHEET):
        sheet(good[i:i + PER_SHEET], folder, i // PER_SHEET + 1)
    return good, gone, unread


def white_gone(db, g):
    """Has this logo lost the white in its owner's own file (logo.white_lost)? No file of theirs kept: nobody can say."""
    import logo
    import place_photos
    from PIL import Image
    town = place_photos.TOWN
    if g["kind"] == "team":
        return False
    try:
        if g["kind"] == "card":
            folder = place_logos.card_folder(town, g["row"]["entry_id"])
            n = json.loads(db.storage_get(f"{folder}/notes.json"))
            src, o = f"{folder}/{n['src']}", n["options"]
        else:
            folder = f"place-sources/{town}/{place_logos.key_of(g['row'])}"
            o = json.loads(db.storage_get(f"{folder}/notes.json"))["flat"]
            src = f"{folder}/flat/{Path(o['src']).name}"
        return logo.white_lost(Image.open(io.BytesIO(db.storage_get(src))), Image.open(g["file"]), o)
    except (DbError, KeyError, OSError, ValueError):
        return False


def prepare(folder, db, today, get=fetch):
    for name in READINGS:  # an earlier prepare's answers: its keys were other logos'
        (folder.parent / name).unlink(missing_ok=True)
    folder.mkdir(parents=True, exist_ok=True)
    for f in folder.iterdir():
        f.unlink()
    todo, later = due(live(db), every_row(db, "logo_looks?select=shows,url,looked_on,settled&order=shows,url"), today)
    good, gone, unread = lay_out(todo, folder, get)
    for g in good:
        if white_gone(db, g):
            g["white_gone"] = True
    (folder / "found.json.new").write_text(json.dumps({"today": str(today), "logos": good, "gone": gone, "later": later},
                                                      indent=1, ensure_ascii=False))
    (folder / "found.json.new").replace(folder / "found.json")  # whole or not at all
    print(f"[logo check] {len(good)} logos to look at, {len(gone)} gone, {unread} not read, {later} more due "
          f"({-(-len(good) // PER_SHEET)} batches in {folder})")
    return good


# --- keep -----------------------------------------------------------------------------------------------------------

def hls(h):
    return colorsys.rgb_to_hls(*(int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)))


def vivid(h):
    """A color a card can wear: not a grey, nor so near black or white that its hue can't be seen."""
    _, light, sat = hls(h)
    return sat > 0.15 and 0.08 < light < 0.94


def card_colors(image, color, colors):
    """The colors a team's card takes from its logo, or None when it already wears one of them (or the logo has none).
    The logo's own colors, the first one that shows as a color in front. BP app's teams.py publish asks too."""
    import team_logos
    apart = lambda a, b: min(x := abs(hls(a)[0] - hls(b)[0]) * 360, 360 - x)  # noqa: E731
    stored = [c for c in [color] + (colors or []) if c]
    worn = next((c for c in stored if vivid(c)), None)
    drawn = [c for c in team_logos.colors(image.copy(), most=6, floor=0.02) if vivid(c)]
    if not drawn or stored and not worn or worn and min(apart(worn, c) for c in drawn) <= NEAR:
        return None  # a team kept grey on purpose (the Bismarck Bobcats) stays grey
    first = next((c for c in team_logos.colors(image.copy()) if vivid(c)), drawn[0])
    return [first] + [c for c in team_logos.colors(image.copy()) if c != first][:2]


def answers_in(text):
    return {a["logo"]: a for a in json_lines(text) if isinstance(a.get("logo"), str)}


def source_of(db, g):
    """Where a place's logo came from, from its notes in place-sources: refused, so no morning picks it again."""
    import place_photos
    try:
        return json.loads(db.storage_get(f"place-sources/{place_photos.TOWN}/{place_logos.key_of(g['row'])}/notes.json"))["flat"].get("from")
    except Exception:  # made on the Mac before notes were kept: called_wrong still keeps the file off
        return None


def take_off(db, g, dry_run):
    """A place's wrong logo comes off, its source refused; logo_looked cleared, so it is looked for next morning.
    Returns the migration that puts it back, or None when it changed since prepare."""
    p, src = g["row"], source_of(db, g)
    if not dry_run and not db.rest("POST", "rpc/take_logo_off", {"p_entry_id": p["entry_id"], "p_logo_url": p.get("logo_url"),
                                                                 "p_source": src}):
        return None
    logo = f"{q(json.dumps(p['search_logo']))}::jsonb" if p.get("search_logo") else "null"
    return (f"update public.places set search_logo = {logo}, logo_url = {q(p['logo_url']) if p.get('logo_url') else 'null'} "
            f"where entry_id = {q(p['entry_id'])};")


def keep(run_, dry_run=False):
    """Kept as the step's lines, so a finish run again neither writes nor reports twice. Anything that breaks is one
    line: a lost morning report costs more than a logo looked at a day late."""
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[morning] logo check failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run_, dry_run):
    from PIL import Image
    folder, db = run_.folder / "logo-check", run_.db
    if not (folder / "found.json").exists():
        return []
    done = run_.part(f"logo-check/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    found = json.loads((folder / "found.json").read_text())
    readings = [answers_in(f.read_text() if f.exists() else "") for f in (run_.folder / n for n in READINGS)]
    lines, splits, looks, count = [], [], [], dict.fromkeys(ANSWERS, 0)
    for g in found["logos"]:
        said = [r.get(g["key"]) or {} for r in readings]
        word = lambda a: (w if (w := str(a.get("answer") or "").strip().lower()) in ANSWERS else "unsure") if a else ""  # noqa: E731
        got = agree("Is this logo right for its name?", g["shows"], told(*map(word, said)), settle="same",
                    agent="logo check", record=splits.append)
        if got is None:  # a helper down: looked at again tomorrow
            continue
        verdict = got or "unsure"  # two different answers: nothing changes
        why = said[0].get("why") or ""
        if verdict == "wrong" and g["kind"] == "place":
            back = take_off(db, g, dry_run)
            if back is None:  # another logo since prepare
                continue
            lines.append(f"- Wrong logo taken off: {g['name']}: {why} ({g['url']}); its own is looked for tomorrow. "
                         f"Right after all? {back}")
        elif verdict == "wrong" and g["kind"] == "team":
            lines.append(f"- Wrong logo: {g['name']}: {why} ({g['url']}); it stays so its games still show, and its own "
                         "is looked for tomorrow")
        elif verdict == "cut" and g["kind"] != "card":
            lines.append(f"- Logo not whole: {g['name']}: {why} ({g['url']}); a whole one is looked for tomorrow")
        elif verdict in ("wrong", "cut"):
            lines.append(f"- Town card logo {'wrong' if verdict == 'wrong' else 'not whole'}: {g['name']}: {why} "
                         f"({g['url']}); a chat changes it (BP app place-photos)")
        if g.get("white_gone") and verdict != "wrong":
            lines.append(f"- Logo lost its own white: {g['name']} ({g['url']}): its owner's file has white this one lacks. "
                         "A chat makes it again (BP app logo-3d)")
        if g["kind"] == "team" and verdict != "wrong":  # another school's logo gives no color
            new = card_colors(Image.open(g["file"]), g["row"].get("color"), g["row"].get("colors"))
            if new:
                if not dry_run:
                    db.rest("PATCH", f"teams?id=eq.{urllib.parse.quote(g['row']['id'])}"
                                     f"&logo_url=eq.{urllib.parse.quote(g['url'], safe='')}",
                            {"color": new[0], "colors": new}, prefer="return=minimal")
                lines.append(f"- Card color from its logo: {g['name']}, {new[0]} (was {g['row'].get('color') or 'none'})")
        count[verdict] += 1
        looks.append({"shows": g["shows"], "url": g["url"], "looked_on": found["today"], "verdict": verdict,
                      "why": why[:300] or None})
    lines += [f"- Logo gone: {g['name']}: its file doesn't open ({g['url']})" for g in found["gone"]]
    if not dry_run:
        if looks:
            db.rest("POST", "logo_looks?on_conflict=shows,url", looks, prefer="resolution=merge-duplicates,return=minimal")
        record_rest(db, splits)
    head = (f"[logo check] {len(looks)} of {len(found['logos'])} logos looked at by both helpers: {count['ok']} right, "
            f"{count['wrong']} wrong, {count['cut']} not whole, {count['unsure']} not sure"
            + (f"; {found['later']} more due" if found.get("later") else "") + (" (dry run: nothing written)" if dry_run else ""))
    done.save([head] + lines)
    return [head] + lines


# --- Self-test ------------------------------------------------------------------------------------------------------

def selftest():
    import tempfile
    from PIL import Image, ImageDraw
    from morning_run import Run, FakeDb
    checks = []
    ok = lambda cond, why: checks.append((bool(cond), why))  # noqa: E731

    def file(fill):
        im = Image.new("RGBA", (300, 300), (0, 0, 0, 0))
        ImageDraw.Draw(im).ellipse([20, 20, 280, 280], fill=fill)
        out = io.BytesIO()
        im.save(out, "PNG")
        return out.getvalue()
    purple, blue = file((78, 40, 118)), file((0, 50, 101))
    today = date(2026, 12, 28)
    base = {"place_id": None, "category": "Window tinting", "links": [], "owner_set": []}
    places = [{**base, "entry_id": "tint", "name": "Tint", "search_logo": {"url": "u/tint", "hue": 215}, "logo_url": "u/tint-pin"},
              {**base, "entry_id": "own", "name": "Own", "search_logo": {"url": "u/own"}, "logo_url": "u/own-pin", "owner_set": ["logo"]},
              {**base, "entry_id": "pin", "name": "Pin", "search_logo": None, "logo_url": "u/pin"},
              {**base, "entry_id": "bare", "name": "Bare", "search_logo": None, "logo_url": None},
              {**base, "entry_id": "gone", "name": "Gone", "search_logo": {"url": "u/gone"}, "logo_url": "u/gone-pin"}]
    teams = [{"id": "a-h", "name": "Anoka-Hennepin", "logo_url": "u/ah", "color": "#003265", "colors": ["#003265"]},
             {"id": "dodge", "name": "Dodge County", "logo_url": "u/comet", "color": "#363C89", "colors": None}]
    cards = [{"id": 1, "entry_id": "series-of-event", "url": "u/card"}]
    looks = [{"shows": "place:pin", "url": "u/pin", "looked_on": "2026-12-20", "settled": False}]
    answers = {"places?select=place_id": places, "teams?select=id,name,logo_url": teams,
               "place_photos?select=id": cards, "logo_looks?select=shows,url,looked_on": looks}
    page = [{"slug": "prep", "name": "Prep", "kind": "School", "picture": "u/prep"}]
    db = FakeDb(answers={**answers, "town_pages?select=slug": page})
    got = live(db)
    ok([g["shows"] for g in got] == ["place:tint", "place:pin", "place:gone", "team:a-h", "team:dodge", "card:series-of-event",
                                     "card:page-prep"],
       f"every logo shown, a pin alone too; an Owner's own and a bare place are left out: {[g['shows'] for g in got]}")
    ok(got[1]["url"] == "u/pin" and got[3]["co_op"] and not got[4]["co_op"], "a joined name says it may be a co-op")

    order = [{"shows": "team:old", "url": "1"}, {"shows": "team:new", "url": "2"}, {"shows": "team:changed", "url": "3b"},
             {"shows": "team:settled", "url": "4"}, {"shows": "team:fresh", "url": "5"}]
    memory = [{"shows": "team:old", "url": "1", "looked_on": "2026-11-28"}, {"shows": "team:changed", "url": "3a", "looked_on": "2026-12-27"},
              {"shows": "team:settled", "url": "4", "looked_on": "2026-01-01", "settled": True},
              {"shows": "team:fresh", "url": "5", "looked_on": "2026-12-01"}]
    first, later = due(order, memory, today, most=2)
    ok([g["shows"] for g in first] == ["team:changed", "team:new"] and later == 1,
       f"new and changed files first, then a month-old look; a settled one never: {first}, {later}")

    ok(card_colors(Image.open(io.BytesIO(purple)), "#003265", ["#003265"])[0] == "#4E2876", "a card no color of its logo is near takes the logo's")
    ok(card_colors(Image.open(io.BytesIO(blue)), "#0A3A70", None) is None, "a near shade stays, as Jesse set it")
    ok(card_colors(Image.open(io.BytesIO(purple)), None, None) == ["#4E2876"], "a team with no color gets its logo's")
    ok(card_colors(Image.open(io.BytesIO(purple)), "#090909", ["#090909"]) is None, "a team kept black stays black")
    ok(card_colors(Image.open(io.BytesIO(file((20, 20, 20)))), "#003265", None) is None, "a black logo changes no color")

    files = {"u/tint": blue, "u/pin": blue, "u/gone": None, "u/ah": purple, "u/comet": blue, "u/card": blue}
    with tempfile.TemporaryDirectory() as tmp:
        r = Run(Path(tmp) / "morning", today, FakeDb(answers={**answers, "rpc/take_logo_off": lambda *a: True}))
        r.db.storage_get = lambda path: json.dumps({"flat": {"from": "https://tint.test/icon.png"}}).encode()
        folder = r.folder / "logo-check"
        laid = prepare(folder, r.db, today, get=files.get)
        batch = (folder / "batch-1.txt").read_text().splitlines()
        key = {g["shows"]: g["key"] for g in laid}
        ok(len(laid) == 4 + 0 and batch[0] == f"Sheet: {folder / 'sheet-1.png'}" and (folder / "sheet-1.png").exists()
           and json.loads(batch[2])["name"], f"the logos due on a sheet, one looked at last week not: {key}")
        say = lambda name, by: (r.folder / name).write_text(  # noqa: E731
            "\n".join(json.dumps({"logo": key[s], "answer": a, "why": "seen"}) for s, a in by.items()))
        say(READINGS[0], {"place:tint": "wrong", "team:a-h": "ok", "team:dodge": "Wrong", "card:series-of-event": "cut"})
        say(READINGS[1], {"place:tint": "wrong", "team:a-h": "ok", "team:dodge": "wrong", "card:series-of-event": "ok"})
        dry = keep(r, dry_run=True)
        ok(not r.db.writes(), f"a dry run writes nothing: {dry}")
        lines = keep(r)
        writes = [c for c in r.db.calls if c[0] in ("PATCH", "POST")]
        off = [c[2] for c in writes if c[1] == "rpc/take_logo_off"]
        ok(off == [{"p_entry_id": "tint", "p_logo_url": "u/tint-pin", "p_source": "https://tint.test/icon.png"}],
           f"a place's wrong logo comes off and its source is refused: {off}")
        ok(any("Wrong logo taken off: Tint" in ln and "logo_url = 'u/tint-pin' where entry_id = 'tint';" in ln for ln in lines),
           f"its line puts it back if they were wrong: {lines}")
        ok([c[1] for c in writes if c[1].startswith("teams?")] == ["teams?id=eq.a-h&logo_url=eq.u%2Fah"]
           and any(ln.startswith("- Wrong logo: Dodge County") for ln in lines),
           "a team's wrong logo stays, so its games show; only the card with the wrong color changes")
        ok("- Logo gone: Gone: its file doesn't open (u/gone)" in lines, "a file that is gone is a line")
        kept = {x["shows"]: x["verdict"] for x in next(c for c in writes if c[1].startswith("logo_looks"))[2]}
        ok(kept == {"place:tint": "wrong", "team:a-h": "ok", "team:dodge": "wrong", "card:series-of-event": "unsure"},
           f"each look kept; two different answers change nothing: {kept}")
        calls = len(r.db.calls)
        ok(keep(r) == lines and len(r.db.calls) == calls, "a finish run again neither writes nor reports twice")
        (r.folder / READINGS[1]).unlink()
        r2 = Run(r.folder, today, FakeDb(answers=answers))
        (folder / "kept.json").unlink()
        ok("0 of 4 logos looked at" in keep(r2)[0] and not [c for c in r2.db.writes() if "two_check" not in str(c)],
           "a helper that didn't answer changes nothing, and its logos wait for tomorrow")

    # A logo beside its owner's own file: a white disc, and the same with its white cut out
    disc = Image.new("RGBA", (300, 300), (0, 0, 0, 0))
    ImageDraw.Draw(disc).ellipse([20, 20, 280, 280], fill=(255, 255, 255, 255))
    ImageDraw.Draw(disc).rectangle([80, 130, 220, 170], fill=(200, 30, 30, 255))
    cut = Image.new("RGBA", (300, 300), (0, 0, 0, 0))
    ImageDraw.Draw(cut).rectangle([80, 130, 220, 170], fill=(200, 30, 30, 255))
    with tempfile.TemporaryDirectory() as tmp:
        disc.save(Path(tmp) / "disc.png")
        cut.save(Path(tmp) / "cut.png")
        store = FakeDb()

        def kept_file(path, o=None):
            if path.endswith("notes.json"):
                return json.dumps({"src": "theirs.png", "options": {}, "flat": {"src": "x/theirs.png"}}).encode()
            return (Path(tmp) / "disc.png").read_bytes()
        store.storage_get = kept_file
        shown = lambda kind, f: {"kind": kind, "file": str(Path(tmp) / f), "row": {"entry_id": "e", "place_id": None}}  # noqa: E731
        ok([white_gone(store, shown(k, f)) for k, f in (("card", "cut.png"), ("place", "cut.png"), ("card", "disc.png"), ("team", "cut.png"))]
           == [True, True, False, False], "a card or place that lost its owner's white is told; one that kept it isn't")

        def none_kept(path):
            raise DbError("GET", path, 404, "no file")
        store.storage_get = none_kept
        ok(not white_gone(store, shown("card", "cut.png")), "no own file kept: nothing said")

    db = FakeDb(answers={"logo_looks?select=shows,url,tried_on": [
        {"shows": "team:a", "url": "1", "tried_on": None}, {"shows": "team:b", "url": "2", "tried_on": "2026-12-20"},
        {"shows": "team:c", "url": "3", "tried_on": "2026-11-20"}]})
    ok(to_replace(db, "team", today) == {"team:a": "1", "team:c": "3"}, "a finder tries a wrong logo again after a month")

    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep"])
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
        prepare(r.folder / "logo-check", r.db, r.today)
    elif a.step == "keep":
        print("\n".join(keep(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
