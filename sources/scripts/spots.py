"""Where each upcoming Event really is, for the map's bubbles (BP app references/map-reset, 2026-10-30).

    python3 sources/scripts/spots.py               # dry run: what it would set, and what has no spot
    python3 sources/scripts/spots.py --maps        # the same with Overture and OpenStreetMap read (2 minutes)
    python3 sources/scripts/spots.py --write       # sets club_events.lat, lng, no_place (service key in the environment)
    python3 sources/scripts/spots.py --selftest

The map puts each of today's Events at `club_events.lat, lng`: the spot where.py's Ladder gives its place line (a
hand spot, no one place, a named venue, its Place's `at:`, and with --maps its Place's address where the Census and
Overture agree), else where Overture and OpenStreetMap agree on the line (find_spots.py; BP app inside-cards 20,
Jesse 2026-11-06), when the maps were read. An Online line, a bare town or a hand `none` sets `no_place` instead, so
the Event page shows no Map button (inside-cards 06). An Event with no spot is listed, so its venue can be added.

The morning job's finish runs this over every upcoming Event, writing only the spots that changed, so a
new Event gets its spot the morning it arrives and a moved one follows it; the first run filled the ones
already listed. Events posted in the app (posting is paused) wait for the next morning. A morning that
couldn't read the two maps leaves the spots they gave as they were, rather than emptying them.
"""
import argparse
import sys
from datetime import date, datetime
from pathlib import Path
from urllib.parse import quote
from zoneinfo import ZoneInfo

import yaml

sys.path.insert(0, str(Path(__file__).resolve().parent))
import registry  # noqa: E402
from towns import DEFAULT, TOWNS  # noqa: E402
from where import NOWHERE, Where, geocode, hand_spots, line_key, no_venue  # noqa: E402
from db import every_row  # noqa: E402

LOCAL = ZoneInfo("America/Chicago")


def fill(db, today, write, entries=None, maps=None, hand=None, geocode=None):
    """Give every Event from `today` on the spot the rules give it now, writing only the ones that
    differ (a new Event, a moved one, a corrected spot; one no longer known is emptied), and return
    the report's lines. `maps`: find_spots.Maps, or None when the morning couldn't read them, and then a
    spot the registry doesn't give stays as it was. `geocode` with the maps: a Place's address is a rung too."""
    root = registry.find_root(Path(__file__).parent)
    entries = entries if entries is not None else registry.load(root)[0]
    places = Where(entries, TOWNS[DEFAULT], hand if hand is not None else hand_spots(root), geocode, maps)
    # Every spot the registry and hand file give: with no maps, a row at one of these lost it (its line changed),
    # and a row elsewhere was placed by the maps or an address, so it stays.
    given = {tuple(at) for at in [*places.ats.values(), *(v[1] for v in places.venues.values()), *places.hand.values()]
             if at != NOWHERE}
    found = {}  # place line -> the maps' answer: a line repeats on a team's whole season
    rows = every_row(db, "club_events?select=id,title,event_date,location,place_entry_id,source_uid,lat,lng,no_place,spot_looked_at"
                         f"&event_date=gte.{today}&status=eq.approved&order=event_date,id")
    changed, missing, nowhere, new = 0, [], 0, {}
    for r in rows:
        # A blank line is its poster's grounds, unless its reader's blank means no venue (Bound's; inside-cards 44).
        at = NOWHERE if no_venue(r["location"], r.get("source_uid")) else places.where(r["location"], None, r["place_entry_id"])["spot"]
        why = "the registry" if at is None or at == NOWHERE or tuple(at) in given else "its Place's address (Census, Overture)"
        if at is None and r.get("spot_looked_at") and r.get("lat") is not None:
            # Placed by its street address (venue_spots.py): only the registry moves it. The maps neither empty it nor
            # move it: a common name agrees far off ("Heritage Hall" in St. Joseph went 107 km, codebase-health-3 20).
            continue
        if at is None and maps is not None:
            if r["location"] not in found:
                found[r["location"]] = maps.find(r["location"])
            at, why = found[r["location"]]
        if at is None and maps is None and (r.get("no_place") or r.get("lat") is not None
                                            and (r["lat"], r["lng"]) not in given):
            continue  # the maps placed it (or found it a town) on an earlier morning: kept until they're read again
        nowhere += at == NOWHERE
        if not at:
            missing.append(r)
        spot = at if at and at != NOWHERE else [None, None]
        want = {"lat": spot[0], "lng": spot[1], "no_place": at == NOWHERE}
        if want == {k: r.get(k) for k in want}:
            continue
        changed += 1
        if spot[0] is not None and r.get("lat") is None:
            new.setdefault((r["location"] or "(no place line)", why), []).append(r)
        if write:
            db.rest("PATCH", f"club_events?id=eq.{quote(r['id'])}", want, prefer="return=minimal")
    verb = "set" if write else "would set"
    lines = [f"- Map spots: {verb} {changed}, {len(rows) - len(missing) - nowhere} placed, {nowhere} at no one place, "
             f"{len(missing)} with no spot"]
    # The new ones, so a wrong one is seen the morning it arrives (Jesse, 2026-11-06)
    if new:
        lines.append(f"- New spots: {sum(map(len, new.values()))} Events at {len(new)} places")
        lines += [f"  - {line} ({len(rs)}): {why}" for (line, why), rs in list(new.items())[:15]]
        lines += [f"  - and {len(new) - 15} more places"] * (len(new) > 15)
    lines += ["- With no spot:"] * bool(missing)
    lines += [f"  - {r['event_date']} {r['title']} · {r['location'] or '(no place line)'} ({r['place_entry_id']})"
              for r in missing[:25]]
    lines += [f"  - and {len(missing) - 25} more"] * (len(missing) > 25)
    return lines


# --- self-test -----------------------------------------------------------------------------------------

def selftest():
    entries = [
        {"id": "sju", "_name": "Saint John's University", "aka": ["SJU"], "address": "2850 Abbey Plaza",
         "_extra": {"at": [45.5810, -94.3926], "venue_at": {"Sexton Arena": [45.5798, -94.3962],
                                                            "Great Hall": [45.5809, -94.3920]}}},
        {"id": "bar-grill-sals", "_name": "Sal's Bar & Grill", "_extra": {"at": [45.56443, -94.32055]}},
        {"id": "church-jospehs-st", "_name": "Church of Saint Joseph", "aka": ["St. Joseph Parish"],
         "_extra": {"at": [45.56417, -94.31874]}},
        {"id": "activities-athletic-csb", "_name": "CSB Athletics", "_extra": {"at": [45.5600, -94.3200]}},
        {"id": "municipal-athletic-complex", "_name": "Municipal Athletic Complex",
         "_extra": {"venue_at": {"Municipal Athletic Center": [45.5731, -94.2276]}}},
        {"id": "st-cloud-area-school-district-742", "_name": "St. Cloud Area School District 742",
         "_extra": {"venue_at": {"South Junior High School": [45.54686, -94.16724]}}},
    ]
    hand = {line_key("Downtown St. Cloud"): [45.5604, -94.1590], line_key("Catholic Community Schools"): NOWHERE}
    failed = 0

    class FakeDb:
        def __init__(self, rows): self.rows, self.patched = rows, []
        def rest(self, method, path, body=None, prefer=None):
            if method == "GET":
                return self.rows
            self.patched.append((path.split("eq.")[1], body))

    class FakeMaps:
        def find(self, line):
            return ([45.98, -94.1], "Overture's 'Pierz Healy High School'") if line.startswith("Pierz") else (None, "no")

    row = lambda i, title, place, entry, lat=None, lng=None, no_place=False: {
        "id": i, "title": title, "event_date": "2026-10-30", "location": place, "place_entry_id": entry,
        "lat": lat, "lng": lng, "no_place": no_place}
    rows = [row("e1", "Hockey", "Municipal Athletic Center, St. Cloud", "activities-athletic-csb"),
            row("e2", "Volleyball", "Rush City High School", "activities-athletic-csb"),
            row("e3", "Raffle", None, "bar-grill-sals", 45.56443, -94.32055),
            row("e4", "Moved game", "Great Hall", "sju", 45.5798, -94.3962),
            row("e5", "Gymnastics", "Pierz High School MAC GYM", "activities-athletic-csb"),
            row("e6", "Webinar", "Online", "sju"),
            row("e7", "Old find", "Pierz High School", "activities-athletic-csb", 45.98, -94.1)]
    checks = []
    db = FakeDb(rows)
    lines = fill(db, date(2026, 10, 30), True, entries, FakeMaps(), hand)
    checks.append((db.patched == [("e1", {"lat": 45.5731, "lng": -94.2276, "no_place": False}),
                                  ("e4", {"lat": 45.5809, "lng": -94.3920, "no_place": False}),
                                  ("e5", {"lat": 45.98, "lng": -94.1, "no_place": False}),
                                  ("e6", {"lat": None, "lng": None, "no_place": True})],
                   f"fill writes only what changed: a new spot, a moved one, the maps' one, no one place: {db.patched}"))
    checks.append((lines[:4] == ["- Map spots: set 4, 5 placed, 1 at no one place, 1 with no spot",
                                 "- New spots: 2 Events at 2 places",
                                 "  - Municipal Athletic Center, St. Cloud (1): the registry",
                                 "  - Pierz High School MAC GYM (1): Overture's 'Pierz Healy High School'"]
                   and "Volleyball" in lines[-1], f"the report lists the new spots and the ones with none: {lines}"))
    db = FakeDb(rows + [row("e8", "Moved off", "Rush City High School", "sju", 45.5810, -94.3926),
                        row("e9", "Town only the maps know", "Ham Lake", "sju", no_place=True)])
    fill(db, date(2026, 10, 30), True, entries, None, hand)
    checks.append(([i for i, _ in db.patched] == ["e1", "e4", "e6", "e8"],
                   f"maps not read: their old spot (e7) and town (e9) stay, none is found (e5), and a registry "
                   f"spot whose line changed is emptied (e8): {db.patched}"))
    # A spot placed by street address (spot_looked_at set, venue_spots.py) stays when the maps ARE read and don't agree.
    db = FakeDb(rows + [dict(row("e10", "Found by address", "Brand New Arena", "sju", 46.1, -94.2), spot_looked_at="2026-11-10T11:00:00+00:00")])
    fill(db, date(2026, 10, 30), True, entries, FakeMaps(), hand)
    checks.append(("e10" not in [i for i, _ in db.patched],
                   f"a spot placed by street address is kept when the maps are read and don't agree: {db.patched}"))
    db = FakeDb([dict(row("e12", "Craft Sale", "Pierz High School", None, 45.56557, -94.31863), spot_looked_at="2026-11-29T13:05:47+00:00")])
    fill(db, date(2026, 10, 30), True, entries, FakeMaps(), hand)
    checks.append((not db.patched, f"nor moved when the maps agree somewhere else (Heritage Hall, 107 km): {db.patched}"))
    # A Place with an address and no `at`: with the maps and the Census read, its Event gets the spot they agree on.
    from find_spots import Names
    gym = {"id": "gym", "_name": "Granite City Gymnastics", "address": "922 21st Ave NE", "_extra": {}}
    maps = FakeMaps()
    maps.overture = Names([["Granite City Gymnastics", 45.5921, -94.1460, "Sauk Rapids"]])
    census = {"922 21st Ave NE, Sauk Rapids, MN": {"matched": "922 21ST AVE NE, SAUK RAPIDS, MN, 56379",
                                                    "lat": 45.59224, "lng": -94.14612}}
    db = FakeDb([row("e11", "Open gym", "Granite City Gymnastics", "gym")])
    lines = fill(db, date(2026, 10, 30), True, entries + [gym], maps, hand, census.get)
    checks.append((db.patched == [("e11", {"lat": 45.59224, "lng": -94.14612, "no_place": False})]
                   and "  - Granite City Gymnastics (1): its Place's address (Census, Overture)" in lines,
                   f"a Place's address is a rung, named in the report: {db.patched} {lines}"))
    # A blank line is its poster's grounds; Bound's blank is no venue given, so no one place (inside-cards 44).
    db = FakeDb([dict(row("e13", "Christmas Program", None, "bar-grill-sals"), source_uid="page:2026-10-30"),
                 dict(row("e14", "MN State Tournament", None, "bar-grill-sals", 45.56443, -94.32055), source_uid="bound:9")])
    fill(db, date(2026, 10, 30), True, entries, FakeMaps(), hand)
    checks.append((db.patched == [("e13", {"lat": 45.56443, "lng": -94.32055, "no_place": False}),
                                  ("e14", {"lat": None, "lng": None, "no_place": True})],
                   f"a blank line at its poster gets its spot, Bound's blank no venue gets none: {db.patched}"))
    for ok, why in checks:
        if not ok:
            failed += 1
            print(f"FAIL {why}")
    print(f"{len(checks) - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--write", action="store_true", help="set the spots (service role key in the environment)")
    ap.add_argument("--maps", action="store_true", help="read Overture and OpenStreetMap too (kept a day in sources/.runs/spots)")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    from db import Db
    import find_spots
    maps = find_spots.read(Path(__file__).resolve().parents[1] / ".runs" / "spots") if args.maps else None
    print("\n".join(fill(Db(), datetime.now(LOCAL).date(), args.write, maps=maps, geocode=maps and geocode)))


if __name__ == "__main__":
    main()
