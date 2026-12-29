"""Where an Event is (BP app codebase-health-3 03): from the place line a reader found, the place line the card shows,
the Place it is at, whether it is online, and its map spot. Every reader, the writer and the spot steps ask here, so a
place rule is one edit with one test.

    python3 sources/scripts/where.py --selftest

  - The place line's name is the part before its first comma, unless a parish's name runs to its own " – Town"
    ("St. Mary, Help of Christians Parish – St. Augusta, 24588 Co Rd 7": watch-every-place 53). A line outside the
    home town ends with its town.
  - The town lists, as main had them: NEAR_TOWNS, the towns the readers count as near (20 miles), ours included; and
    TOWN_KEYS, the towns that are no one place to every step. Joining them (Freeport near, 11 more towns bare) is a
    proposal in codebase-health-3 03: Freeport near would retitle the Joes' "vs Freeport Black Sox" games.
  - Online: a card shows Online for a title naming virtual, Zoom or a webinar, or a place line "Online" or "Virtual".
    A place line of online words only ("Zoom webinar", "Livestream") is no one place. The diocese reader drops an
    Event whose title or place line names virtual, online, Zoom or a webinar (IN_PERSON_NOT).
  - The Place a line names (place_for): the line whole, else the longest known name inside it, else none; the Event's
    poster stands in for its picture.
  - The spot's Ladder, first rung that answers:
      1. sources/spots/*.yaml, the line matched whole with its town: a hand spot, or none (no one place);
      2. an Online line, a bare town, a town and another state, or a state or region alone (is_nowhere): no one
         place (NOWHERE), unless the line is a Place's or a venue's own name; so is a blank line whose reader gave no
         venue (no_venue, spots.fill's: the line alone can't tell it from an Event at its poster's);
      3. a venue the town file's `venue_at:` names: the line whole, else the longest venue inside it, from the
         poster's own Place or, 16 letters and up, anyone's ("City Hall" from another town's host is not ours);
      4. the Place the line names (its poster's own for an empty line): its `at:`, else its address where the Census
         geocoder and Overture agree (spot(); needs the maps, so a Mac command: `spots.py --maps`).
    The maps' own rung (Overture and OpenStreetMap agreeing on the line) is spots.fill's, after this one.
  Never the host's own grounds as a guess, since most unknown places are away games.
"""
import functools
import json
import math
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

import yaml

NOWHERE = "nowhere"  # a line that names no one place, as opposed to one nothing knows yet
# Readers whose blank place line means "its source gave no venue", never "at the poster": Bound posts a meet, a
# tournament or a show held elsewhere with no LOCATION ("MN State Tournament", BP app inside-cards 44), and its reader
# reads no venue as far as an away game. Such an Event is at no one place, not on its poster's grounds.
NO_VENUE = ("bound:",)


def no_venue(line, uid):
    """A blank place line from a reader whose blank means no venue given (NO_VENUE), by the Event's source_uid."""
    return not (line or "").strip() and str(uid or "").startswith(NO_VENUE)

# --- the place line -------------------------------------------------------------------------------------

# The towns within 20 miles that a reader names: read_events.NEARBY's, the diocese's parish towns 7 to 14 miles off, ours.
NEAR_TOWNS = {"Albany", "Avon", "Clearwater", "Cold Spring", "Collegeville", "Eden Valley", "Holdingford",
              "Kimball", "Luxemburg", "Rice", "Richmond", "Rockville", "Royalton", "Sartell", "Sauk Rapids",
              "St. Augusta", "St. Cloud", "St. Joseph", "St. Stephen", "Waite Park"}
STREET_WORDS = {"street": "st", "saint": "st", "avenue": "ave", "road": "rd", "drive": "dr", "lane": "ln",
                "east": "e", "west": "w", "north": "n", "south": "s", "theatre": "theater", "county": "co",
                # JoeTown's "25 First Ave NW" is the registry's "25 1st Ave NW" (smooth-mornings 08).
                "first": "1st", "second": "2nd", "third": "3rd", "fourth": "4th", "fifth": "5th"}
OWN_TOWN = re.compile(r"([^–\d]+?)\s+–\s+([^,–]+)")  # "St. Wendelin Parish – Luxemburg, 22714 State Highway 15"


def town_of(address):
    """The town an address names, as NEAR_TOWNS writes it: "…, St Cloud, MN, 56301" is St. Cloud; "MN" names none."""
    town = re.search(r"([^,]+),\s*(?:MN|Minnesota)\b", address or "")
    return town and re.sub(r"^(?:St\.?|Saint)\s+", "St. ", town[1].strip())


def venue_of(address):
    """(the venue's name, its town) of a raw place line. A parish's name carries its own town, truer than its mail's:
    "St. Wendelin Parish – Luxemburg, 22714 State Highway 15, St. Cloud" is St. Wendelin Parish, Luxemburg."""
    named = OWN_TOWN.match(address or "")
    town = named and town_of(f"{named[2]}, MN")
    return (named[1], town) if town in NEAR_TOWNS else ((address or "").split(",")[0].strip(), town_of(address))


def place_key(text):
    """A place line or name reduced to what tells places apart: the part before its first comma (the town comes
    after it), saint/street/ordinals spelled one way, no leading "the", letters and digits. A parish's " – Town"
    stays in its key, as every registry key and Event was keyed: venue_of is the reader's, not the key's."""
    t = (text or "").lower().split(",")[0].replace("’", "'").replace("&", " and ")
    t = " ".join(STREET_WORDS.get(w, w) for w in re.findall(r"[a-z0-9']+", t))
    return re.sub(r"[^a-z0-9]", "", re.sub(r"^the ", "", t))


# A town is no one place: an address that reads only "St Joseph" must not claim every "St. Joseph ..." place line
# (Bloom Styling's did, 2026-10-16).
TOWN_KEYS = {"stjoseph", "collegeville", "stcloud", "sartell", "waitepark", "avon", "coldspring", "albany",
             "freeport", "saukrapids", "stjosephmn", "minnesota", "mn"}


def town_key(name):
    """A town's name to compare: "Saint Joseph, MN" and "St. Joseph" are one."""
    t = re.sub(r"[^a-z ]", "", (name or "").lower().replace("saint", "st"))
    return " ".join(w for w in t.split() if w not in ("mn", "minnesota"))


def place_line(line, town, home):
    """The line the card shows: a line outside the home town ends with its town; no line at all is the town."""
    loc = (line or "").strip()
    if town_key(town) != town_key(home) and town_key(town) not in town_key(loc):
        loc = f"{loc}, {town}" if loc else town
    return loc or None


# --- online and no one place ----------------------------------------------------------------------------

ONLINE_WORDS = {"online", "virtual", "zoom", "webinar", "livestream"}  # a place line of these only is no one place
ONLINE_TOO = {"event", "only", "via", "on", "meeting", "class", "and", "or", "the"}  # "Online via Zoom", not "Zoom Room"
# A title the card shows Online for: not "online" or "livestream", so "Silent Auction – bid online" and "Mass with
# Livestream" keep their place.
ONLINE = re.compile(r"\b(?:virtual|webinar|zoom)\b", re.I)
IN_PERSON_NOT = re.compile(r"\b(?:virtual|online|zoom|webinar)\b", re.I)  # the diocese reader's, on title and place


def online(title, line):
    """The card says Online: its title names virtual, Zoom or a webinar, or its place line is "Online" or "Virtual"."""
    return bool(ONLINE.search(title or "")) or (line or "").strip().lower() in ("online", "virtual")


def words(text):
    """A name as words to compare: lower case, no apostrophes, & as and, saint and street words one way."""
    t = (text or "").lower().replace("’", "'").replace("'", "").replace("&", " and ")
    return [{"brother": "br"}.get(w, STREET_WORDS.get(w, w)) for w in re.findall(r"[a-z0-9]+", t)]


def is_online(line):
    """A place line that says only online: "Online", "Zoom webinar", "Online via Zoom"; not "Virtual Reality Center"."""
    ws = set(words(line))
    return bool(ws & ONLINE_WORDS) and ws <= ONLINE_WORDS | ONLINE_TOO


# The other 49 states: name, postal code, and the short forms a schedule prints ("Naples, Fla.", "Fargo, N.D.").
# "Was." is one schedule's own Wash. (no-one-place 01).
STATES = [s.split() for s in """Alabama AL Ala|Alaska AK|Arizona AZ Ariz|Arkansas AR Ark|California CA Calif Cal|
Colorado CO Colo|Connecticut CT Conn|Delaware DE Del|Florida FL Fla|Georgia GA Ga|Hawaii HI|Idaho ID|Illinois IL Ill|
Indiana IN Ind|Iowa IA|Kansas KS Kan Kans|Kentucky KY Ky|Louisiana LA La|Maine ME|Maryland MD Md|Massachusetts MA Mass|
Michigan MI Mich|Mississippi MS Miss|Missouri MO Mo|Montana MT Mont|Nebraska NE Neb Nebr|Nevada NV Nev|New_Hampshire NH|
New_Jersey NJ|New_Mexico NM|New_York NY|North_Carolina NC|North_Dakota ND|Ohio OH|Oklahoma OK Okla|Oregon OR Ore|
Pennsylvania PA Penn Pa|Rhode_Island RI|South_Carolina SC|South_Dakota SD|Tennessee TN Tenn|Texas TX Tex|Utah UT|
Vermont VT Vt|Virginia VA Va|Washington WA Wash Was|West_Virginia WV W.Va|Wisconsin WI Wis Wisc|Wyoming WY Wyo""".split("|")]
STATE_CODES = {s[1] for s in STATES}  # as written, capitals: "Gym, ms" in small letters is no state
STATE_NAMES = {re.sub(r"[^a-z]", "", s[0].lower()) for s in STATES}
STATE_SHORT = {re.sub(r"[^a-z]", "", w.lower()) for s in STATES for w in s[2:]}  # with its dot: "Lot B, Mass" is no state
MINNESOTA = {"mn", "minn", "minnesota"}
COMPASS = {"northern", "southern", "eastern", "western", "central", "upstate"}
# Words that end a place's name (find_spots' rule 2 cuts at them), and a few more that make a line a venue's: "Pierz
# High School MAC GYM, Wis." is no town. A town that holds one ("Overland Park, Kan.") only keeps its Map button.
HEADS = {"school", "schools", "arena", "center", "centre", "university", "college", "academy", "complex", "hall",
         "fieldhouse", "rink", "forum", "stadium", "church", "park", "zoo"}
VENUE_WORDS = HEADS | {"gym", "gymnasium", "field", "dome", "pool"}


def other_state(part):
    """A comma part that names a state other than Minnesota: "Fla.", "S.C.", "IA", "Iowa", "North Dakota". A short
    form needs its dot, since Mass, Miss, Wash and Ore are words too."""
    bare = re.sub(r"[.\s]", "", part or "")
    return bare in STATE_CODES or bare.lower() in STATE_NAMES or (part or "").rstrip().endswith(".") and bare.lower() in STATE_SHORT


@functools.cache
def mn_cities():
    """The key of each of Minnesota's cities (sources/spots/minnesota-cities.txt), read once, when first asked."""
    lines = (Path(__file__).resolve().parent.parent / "spots" / "minnesota-cities.txt").read_text(encoding="utf-8")
    return {place_key(t) for t in lines.splitlines() if t and not t.startswith("#")}


def region(part):
    """A comma part that is a state, with or without a compass word: "Florida", "Southern California", "Central
    Minnesota". A compass word alone is none."""
    rest = [w for w in part.split() if w.lower() not in COMPASS]
    return bool(rest) and (other_state(" ".join(rest)) or len(rest) < len(part.split()) and " ".join(rest).lower() in MINNESOTA)


def nowhere_why(line):
    """Why a place line names no one place, in the report's words, else None. Works without the maps, on the whole
    line: a town inside a longer line ("Northfield High School", "Naples, Fla., Community School of Naples") is a
    venue's. A note in brackets at its end is not read ("Northfield, Minn. (STO)"), unless it names a venue
    ("Collegeville (Saint John's University)")."""
    note = re.search(r"\(([^)]*)\)\s*$", line or "")
    cut = note and not set(words(note.group(1))) & VENUE_WORDS
    parts = [p.strip() for p in (line or "")[:note.start() if cut else None].split(",") if words(p)]
    if is_online(line):
        return "online"
    if not parts:
        return None
    if all(place_key(p) in TOWN_KEYS for p in parts):
        return "a near town"
    if len(parts) == 2 and other_state(parts[1]) and not set(words(parts[0])) & VENUE_WORDS:
        return "a town and another state"
    if all(region(p) for p in parts):
        return "a state or a region"
    if all(place_key(p) in TOWN_KEYS | mn_cities() or place_key(p) in MINNESOTA for p in parts):
        return "a Minnesota town"
    return None


def is_nowhere(line):
    """An Online line, a bare town ("St. Cloud, MN", "Northfield"), a town and another state ("Naples, Fla.") or a
    state or region alone ("Southern California"): works without the maps."""
    return nowhere_why(line) is not None


# --- the Place a line names -----------------------------------------------------------------------------

def longest_inside(key, keys):
    """The longest known name (8 letters and up) inside a line's key, else None: "Centennial Park shelter"."""
    inside = [k for k in keys if len(k) >= 8 and k in key]
    return max(inside, key=len) if inside else None


def names_index(entries):
    """Every name, other name (`aka`), venue and address an entry answers to -> every entry answering
    to it, in file order: two shops in one building share its address (White Peony and W|R Home)."""
    index = {}
    for e in entries:
        if e.get("status") == "retired":
            continue
        for name in [e["_name"], *(e.get("aka") or []), *(e.get("venues") or []), e.get("address")]:
            key = place_key(name)
            if name and key and key not in TOWN_KEYS and e["id"] not in index.get(key, []):
                index.setdefault(key, []).append(e["id"])
    return index


def town_part(line):
    """The town a place line ends with, as a key ("St. Joseph Parish, Waite Park" -> "waitepark"), else None."""
    parts = [place_key(re.sub(r"\b(?:MN|Minn|Minnesota)\b|\d{5}", " ", p, flags=re.I)) for p in (line or "").split(",")[1:]]
    parts = [p for p in parts if p]
    return parts[-1] if parts and parts[-1] in TOWN_KEYS else None


def home_of(entries, town):
    """(the town's key, the ids of the Places whose map point is inside its box): place_for's `home`."""
    s, w, n, e = town["bbox"]
    inside = {x["id"] for x in entries
              if (at := (x.get("_extra") or x).get("at")) and s <= at[0] <= n and w <= at[1] <= e}
    return town_part(f", {town['label']}"), inside


def place_for(place, poster, index, home=None):
    """(entry ids, True) for the place an event happens at: its place line matched whole, or the
    longest known name inside it. Otherwise (the poster's ids, False): the entry that published the event stands
    in, so the card still gets a picture. `home` (home_of): a line ending with another town never lands on one of
    the home town's own Places, only on a namesake there: Waite Park's "St. Joseph Parish" isn't the Church of Saint
    Joseph (BP app nothing-scheduled 07). A Place with no map point still matches."""
    away = home and town_part(place) not in (None, home[0])
    ok = (lambda ids: [i for i in ids if i not in home[1]]) if away else (lambda ids: ids)
    key = place_key(place)
    if key in index and ok(index[key]):
        return ok(index[key]), True
    inside = longest_inside(key, (k for k in index if ok(index[k])))
    if inside:
        return ok(index[inside]), True
    return index.get(place_key(poster)), False


# --- spots ----------------------------------------------------------------------------------------------

def line_key(line):
    """A place line with its town, as the hand file matches it: "VA Medical Center, St. Cloud" isn't Minneapolis's."""
    return place_key((line or "").replace(",", " "))


def hand_spots(root):
    """sources/spots/*.yaml: each place line, matched whole, -> [lat, lng], or NOWHERE for null. A value that is
    neither raises ValueError naming it (the self-test reads the real files, so CI stops a bad edit)."""
    found = {}
    for path in sorted((Path(root) / "sources" / "spots").glob("*.yaml")):
        for line, at in (yaml.safe_load(path.read_text()) or {}).items():
            if at is not None and not (isinstance(at, list) and len(at) == 2
                                       and all(isinstance(x, (int, float)) for x in at)
                                       and 43 < at[0] < 50 and -98 < at[1] < -89):
                raise ValueError(f"{path.name}: {line!r} needs [lat, lng] in Minnesota or null, not {at!r}")
            found[line_key(line)] = list(at) if at else NOWHERE
    return found


# A venue name this long names one building wherever it's written; shorter ones match only their own Place's lines.
ANYONE_S = 16
NEAR = 300  # metres: the Census point and Overture's for one Place
CENSUS = "https://geocoding.geo.census.gov/geocoder/locations/onelineaddress?"


def geocode(address, opener=urllib.request.urlopen):
    """{"matched", "lat", "lng"} from the US Census geocoder (free, public domain), None when it knows no such
    address; a RuntimeError when it didn't answer (a morning later is soon enough)."""
    from run import UA
    u = CENSUS + urllib.parse.urlencode({"address": address, "benchmark": "Public_AR_Current", "format": "json"})
    for attempt in range(3):
        try:
            with opener(urllib.request.Request(u, headers={"User-Agent": UA}), timeout=30) as r:
                m = json.load(r)["result"]["addressMatches"]
            time.sleep(0.3)
            return {"matched": m[0]["matchedAddress"], "lat": round(m[0]["coordinates"]["y"], 5),
                    "lng": round(m[0]["coordinates"]["x"], 5)} if m else None
        except Exception as e:
            err = e
            time.sleep(2 * (attempt + 1))
    raise RuntimeError(f"the Census geocoder didn't answer ({' '.join(str(err).split())[:100]})")


def metres(a, b):
    x = math.radians(b[1] - a[1]) * math.cos(math.radians((a[0] + b[0]) / 2))
    return 6371000 * math.hypot(x, math.radians(b[0] - a[0]))


class Where:
    """One town's answers. `entries`: the town file's; `town`: its sources/towns/ settings (None: no home town);
    `hand`: hand_spots; `geocode` and `maps` (find_spots.Maps): the address rung's two sources, None to skip it."""

    def __init__(self, entries, town=None, hand=None, geocode=None, maps=None):
        self.entries = {e["id"]: e for e in entries}
        self.town, self.hand, self.geocode, self.maps = town, hand or {}, geocode, maps
        self.names, self.home = names_index(entries), town and home_of(entries, town)
        self.venues, self.ats = {}, {}  # venue key -> (its entry, [lat, lng]); entry id -> [lat, lng]
        for e in entries:
            extra = e.get("_extra") or e
            if extra.get("at"):
                self.ats[e["id"]] = list(extra["at"])
            for name, at in (extra.get("venue_at") or {}).items():
                key = place_key(name)
                if key and key not in TOWN_KEYS:
                    self.venues[key] = (e["id"], list(at))
        self._spots = {}

    def where(self, line, town=None, poster=None):
        """{"line", "place", "named", "online", "spot"} for a raw place line in `town` (None: the line says it),
        posted by the Place `poster` (an entry id). `place` is the Place the line names, else the poster's (named
        False); `spot` is [lat, lng], NOWHERE or None."""
        home = self.town["label"] if self.town else town
        full = f"{line or ''}, {town}" if town and not town_part(line) else line
        ids, named = place_for(full or "", None, self.names, self.home)
        on = online("", line)
        return {"line": "Online" if on else place_line(line, town or home, home),
                "place": (ids or [None])[0] if named else poster, "named": named, "online": on,
                "spot": self.spot_of(full, poster, ids if named else None)}

    def spot_of(self, line, poster, ids):
        if line_key(line) in self.hand:
            return self.hand[line_key(line)]
        key = place_key(line)
        # A Place or a venue named as a town is ("Knife River" is a business here and a place up north) stays itself.
        if is_nowhere(line) and key not in self.names and key not in self.venues:
            return NOWHERE
        if key in self.venues:
            return self.venues[key][1]
        inside = longest_inside(key, [k for k, (owner, _) in self.venues.items() if owner == poster or len(k) >= ANYONE_S])
        if inside:
            return self.venues[inside][1]
        return next((s for i in (ids or [] if key else [poster]) if (s := self.spot(i))), None)

    def spot(self, place):
        """A Place's spot: its `at`, else its address where the Census and Overture agree, else None."""
        if place in self.ats or place not in self.entries:
            return self.ats.get(place)
        if place not in self._spots:
            self._spots[place] = self.by_address(self.entries[place])
        return self._spots[place]

    def by_address(self, e):
        """The Census point for the Place's address in the town Overture puts a place of its name, when the two lie
        within NEAR and the Census matched the same street number. The town file's addresses carry no town."""
        address = str((e.get("_extra") or e).get("address") or e.get("address") or "")
        number = re.match(r"\d+\b", address)
        if not (number and self.geocode and self.maps):
            return None
        hits = [h for n in [e["_name"], *(e.get("aka") or [])] for h in self.maps.overture.having(words(n)) if h[3]]
        for name, lat, lng, town in hits[:5]:  # a chain's other branches: the Census point must be by this one
            try:
                got = self.geocode(f"{address}, {town}, MN")
            except RuntimeError:
                return None
            same = got and re.match(rf"{number[0]}\b", got["matched"] or "")
            if same and metres((lat, lng), (got["lat"], got["lng"])) <= NEAR:
                return [got["lat"], got["lng"]]
        return None


# --- self-test -----------------------------------------------------------------------------------------

def selftest():
    import registry
    from towns import DEFAULT, TOWNS
    failed, n = 0, 0

    def check(ok, why):
        nonlocal failed, n
        n += 1
        if not ok:
            failed += 1
            print(f"FAIL {why}")

    # The real town file and hand spots: the past faults, each as it came (watch-every-place 50 and 53).
    root = registry.find_root(Path(__file__).parent)
    real = Where(registry.load(root)[0], TOWNS[DEFAULT], hand_spots(root))
    # The parish musical: the paper's address cut at its first comma said "St. Mary, St. Cloud", with no spot (53).
    name, town = venue_of(  # the paper's LOCATION, live 2026-11-26
        "St. Mary, Help of Christians Parish – St. Augusta, 24588 Co Rd 7 – St. Augusta, St. Cloud, MN, 56301-8779")
    check((name, town) == ("St. Mary, Help of Christians Parish", "St. Augusta"), f"the musical's place: {name!r}, {town!r}")
    w = real.where(name, town, "diocese")
    check(w["line"] == "St. Mary, Help of Christians Parish, St. Augusta" and w["spot"] == [45.4799, -94.15354],
          f"the musical's line and its parish's spot: {w}")
    w = real.where("The La", None, "la-playette")
    check(w["place"] == "la-playette" and w["named"] and w["spot"] == [45.5652, -94.31805],
          f"\"The La\" is La Playette, at its door (50): {w}")
    w = real.where("Lake Sagatagan beach, Saint John's Abbey Arboretum", None, "sju")
    check(w["spot"] == [45.57887, -94.39126], f"the hike starts on the beach, not by Sexton Arena (50): {w}")
    w = real.where("Outdoor U, SJU", None, "stearns-county")
    check(w["place"] == "sju" and w["spot"] == [45.58147, -94.38988], f"Outdoor U is at Saint John's, its own spot: {w}")
    w = real.where("Online", None, "boutique-peony-white")
    check(w["online"] and w["line"] == "Online" and w["spot"] == NOWHERE, f"Online is no one place: {w}")
    w = real.where("St. Joseph Parish", None, "knights")
    check(w["place"] == "church-jospehs-st" and w["spot"] == [45.56417, -94.31874], f"a Place's other name: {w}")
    w = real.where("St. Joseph Parish", "Waite Park", "knights")
    check(w["line"] == "St. Joseph Parish, Waite Park" and not w["named"] and w["spot"] is None,
          f"a nearby town's namesake is not the home town's Place (nothing-scheduled 07): {w}")
    w = real.where("SJU", None, "csbsju-events")
    check(w["place"] == "sju" and w["spot"] == [45.57967, -94.39362], f"a Place's short name: {w}")
    # Lines that opened the wrong place in Apple Maps, as they are stored, each with its poster (BP app no-one-place 03).
    for line, poster, want in (
            ("Rogers and Target Gallery, Collegeville", "sju", [45.58085, -94.3968]),
            ("Gorecki Gallery, CSB, Collegeville", "sju", [45.55919, -94.32142]),  # at Saint Ben's, whatever town the line says
            ("Pellegrene Auditorium, Collegeville", "minnesota-prescribed-fire-council", [45.5806, -94.39063]),
            ("Guild Hall, Collegeville", "st-johns-prep", [45.5804, -94.395]),
            ("Government Center Field", "city-of-st-joseph", [45.5611, -94.31434]),
            ("Park Center Activities Entrance North Gym (Auxiliary)", "sauk-rapids-rice-high-school", [45.08966, -93.34341]),
            ("Park Center Activities Entrance South Gym (Main)", "sauk-rapids-rice-high-school", [45.08966, -93.34341]),
            ("Diocese event", "church-jospehs-st", NOWHERE)):
        check(real.where(line, None, poster)["spot"] == want, f"{line!r} from {poster}: {real.where(line, None, poster)['spot']}, want {want}")
    # The town lists as main had them: NEARBY's towns and the parish towns are near, Freeport is not, so the Joes'
    # games keep "vs Freeport Black Sox" (codebase-health-3 review).
    w = real.where("Collegeville", None, "sju")
    check(w["spot"] == NOWHERE and not w["named"], f"a bare nearby town is no one place: {w}")
    from read_events import NEARBY, nickname
    check({t for t, _ in NEARBY.values()} <= NEAR_TOWNS and {"Waite Park", "St. Augusta", "Luxemburg"} <= NEAR_TOWNS
          and "Freeport" not in NEAR_TOWNS and "rice" not in TOWN_KEYS, "the town lists are main's")
    check(nickname("Freeport Black Sox") == "Freeport Black Sox", f"a Freeport team keeps its town: {nickname('Freeport Black Sox')!r}")
    # One Online, as main had it (codebase-health-3 review): the card's words are virtual, Zoom and webinar.
    for title, line, want in (("Book club", "Online", True), ("Book club", "Virtual", True), ("Zoom book club", "", True),
                              ("Grief webinar", "Library", True), ("Silent Auction – bid online", "Parish Hall", False),
                              ("Mass with Livestream", "Church of Saint Joseph", False),
                              ("Book club", "Online via Zoom", False), ("Book club", "Zoom Room", False)):
        check(online(title, line) == want, f"{title!r} at {line!r}: Online is {want}")
    w = real.where("Online", None, "boutique-peony-white")
    check(w["online"] and w["line"] == "Online", f"an Online line shows Online: {w}")
    check(not IN_PERSON_NOT.search("Mass with Livestream — St. Joseph, Church of St. Joseph"),
          "the diocese reader keeps a Mass with Livestream")
    check(IN_PERSON_NOT.search("Silent Auction – bid online") and IN_PERSON_NOT.search("Zoom rosary"),
          "the diocese reader drops what main's dropped: online, Zoom")
    # A " – Town" stays in a name's key, as main keyed it: venue_of cuts it for the reader only.
    for name, want in (("St. Wendelin Parish – Luxemburg, 22714 State Highway 15, St. Cloud", "stwendelinparishluxemburg"),
                       ("St. Mary, Help of Christians Parish – St. Augusta, 24588 Co Rd 7", "stmary"),
                       ("Church of St. Joseph, 12 College Ave N", "churchofstjoseph")):
        check(place_key(name) == want, f"place_key({name!r}) is {place_key(name)!r}, want {want!r}")

    # The address rung: a Place with an address and no `at` gets a spot where the Census and Overture agree.
    from find_spots import Maps
    gym = {"id": "gym", "_name": "Granite City Gymnastics", "address": "922 21st Ave NE", "_extra": {}}
    maps = Maps([["Granite City Gymnastics", 45.5921, -94.1460, "Sauk Rapids"]], [], [])
    census = {"922 21st Ave NE, Sauk Rapids, MN": {"matched": "922 21ST AVE NE, SAUK RAPIDS, MN, 56379",
                                                    "lat": 45.59224, "lng": -94.14612}}
    asked = []
    fake = lambda a: asked.append(a) or census.get(a)  # noqa: E731
    w = Where([gym], geocode=fake, maps=maps).where("Granite City Gymnastics", None, "gym")
    check(w["place"] == "gym" and w["spot"] == [45.59224, -94.14612], f"the Census point Overture agrees with: {w}")
    w = Where([gym], geocode=fake, maps=maps).where("", None, "gym")
    check(w["spot"] == [45.59224, -94.14612], f"no place line: its own Place's address: {w}")
    far = {k: dict(v, lat=45.6100) for k, v in census.items()}
    check(Where([gym], geocode=far.get, maps=maps).spot("gym") is None, "2 km from Overture's: no spot")
    check(Where([gym], geocode={}.get, maps=maps).spot("gym") is None, "an address the Census doesn't know: no spot")
    other = {k: dict(v, matched="900 21ST AVE NE, SAUK RAPIDS, MN, 56379") for k, v in census.items()}
    check(Where([gym], geocode=other.get, maps=maps).spot("gym") is None, "the Census matched another number: no spot")
    check(Where([gym], geocode=fake).spot("gym") is None and Where([gym], maps=maps).spot("gym") is None,
          "with no maps or no geocoder, the rung waits")
    asked.clear()
    many = Where([gym], geocode=fake, maps=maps)
    many.spot("gym"), many.spot("gym")
    check(len(asked) == 1, f"one Census call a Place a run: {asked}")

    # The Ladder on a small town file (from spots.py's table, inside-cards 20 to nothing-scheduled 07).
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
        {"id": "harmony", "_name": "Harmony", "_extra": {"at": [45.5650, -94.3190]}},  # a shop; Harmony is a city too
    ]
    hand = {line_key("Downtown St. Cloud"): [45.5604, -94.1590], line_key("Catholic Community Schools"): NOWHERE}
    small = Where(entries, TOWNS[DEFAULT], hand)
    for location, poster, want, why in [
        ("Sexton Arena, Collegeville", "sju", [45.5798, -94.3962], "a named venue wins over its Place's door"),
        ("The Great Hall", "sju", [45.5809, -94.3920], "a venue with 'the' in front"),
        ("SJU, Collegeville", "sju", [45.5810, -94.3926], "the Place's own name: its door"),
        ("", "bar-grill-sals", [45.56443, -94.32055], "no place line: the Place itself"),
        (None, "bar-grill-sals", [45.56443, -94.32055], "no place line at all"),
        ("Municipal Athletic Center, St. Cloud", "activities-athletic-csb", [45.5731, -94.2276],
         "an away game goes where it's played"),
        ("Rush City High School", "activities-athletic-csb", None, "an unknown place is never the host's grounds"),
        ("Online", "sju", NOWHERE, "online is no one place"),
        ("Collegeville", "sju", NOWHERE, "a bare town is no one place"),
        ("Northfield", "sju", NOWHERE, "so is any Minnesota town (no-one-place 01)"),
        ("Naples, Fla.", "sju", NOWHERE, "a town and another state"),
        ("Southern California", "bar-grill-sals", NOWHERE, "a region"),
        ("Harmony", "sju", [45.5650, -94.3190], "a Place named as a Minnesota city is stays that Place"),
        ("Great Hall, SJU", "csbsju-events", [45.5809, -94.3920], "anyone's line that is the venue's name whole"),
        ("Sartell Great Hall", "sartell-high-school", None, "a short venue name inside another host's line is not it"),
        ("South Junior High School Gym, East", "kennedy-community-school", [45.54686, -94.16724],
         "a long venue name inside anyone's line"),
        ("SJU", "csbsju-events", [45.5810, -94.3926], "a line naming a Place goes to that Place, whoever posted it"),
        ("Downtown St. Cloud", "328-american-legion-post", [45.5604, -94.1590], "a hand spot, matched whole"),
        ("Downtown St. Cloud Library", "328-american-legion-post", None, "a hand spot isn't matched inside a line"),
        ("Catholic Community Schools", "st-joseph-catholic-school", NOWHERE, "a hand none: several schools"),
        ("St. Joseph Parish", "knights", [45.56417, -94.31874], "a home-town Place's other name"),
        ("St. Joseph Parish, Waite Park", "knights", None, "its namesake in another town is not it (nothing-scheduled 07)"),
    ]:
        got = small.where(location, None, poster)["spot"]
        check(got == want, f"{why}: {location!r} -> {got}, want {want}")
    # Is it no one place, with no maps (from find_spots.py's table).
    for line, want in (("Zoom webinar", True), ("Online via Zoom", True), ("St. Joseph", True), ("St. Cloud, MN", True),
                       ("Online Store Pickup Lot", False), ("Virtual Reality Center", False),
                       ("St. Cloud, Lake George Park", False), ("", False),
                       # A town, a state or a region alone, as the live lines of 2026-12-23 wrote them (no-one-place 01).
                       ("Southern California", True), ("Florida", True), ("Central Minnesota", True),
                       ("Naples, Fla.", True), ("Shawnee, Kan.", True), ("Spokane, Was.", True), ("Fargo, N.D.", True),
                       ("Myrtle Beach, S.C.", True), ("Indianola, Iowa", True), ("Northfield", True),
                       ("St. Louis, Mo.", True), ("Atlanta, Ga.", True), ("Erie, Pa.", True), ("(Online)", True),
                       ("Northfield, Minn. (STO)", True), ("Minneapolis", True), ("St. Paul", True), ("Arden Hills", True),
                       # A venue, whatever town or state its line holds.
                       ("Eau Claire, Wis., Sonnentag Fieldhouse", False), ("Naples, Fla., Community School of Naples", False),
                       ("Husky Dome, St. Cloud", False), ("Mora Civic Center", False), ("Blake School", False),
                       ("Fargodome, Ndsu", False), ("Northfield High School", False), ("Buena Vista Ski Resort", False),
                       ("Minnesota State Capitol, St. Paul", False), ("Diocese event", False),
                       ("Lot B, Mass", False), ("Lot B, La", False), ("Tucson, Ariz. (Kino Sports Complex)", False),
                       ("Collegeville (Saint John's University)", False),
                       ("Pierz High School MAC GYM, Wis.", False), ("Gym, ms", False), ("Central", False),
                       # The Census's unincorporated places are not on the list: this one is our own Place's name.
                       ("St. John's University", False)):
        check(is_nowhere(line) == want, f"is_nowhere({line!r}) is {not want}")
    try:
        got = hand_spots(root)
        check(bool(got) and all(v == NOWHERE or len(v) == 2 for v in got.values()), "sources/spots/ reads: a spot or null")
    except ValueError as e:
        check(False, str(e))
    print(f"{n - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        selftest()
    sys.exit(__doc__)
