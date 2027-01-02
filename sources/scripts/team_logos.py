#!/usr/bin/env python3
"""
team_logos.py: a team with no logo gets its own, each morning, when two checks agree (BP app game-card 17).

A game shows nowhere until both its teams have logos (game-card 16), so a new team's logo is looked for with no one
asking (Jesse, 2026-11-09: "i dont have to accept rather it has evals to make sure its the correct team").

`prepare` takes the teams with no logo that have a game waiting, at most MAX, rotated by the day so a team never
found doesn't block the rest, and looks each one up: the state league's school page first (free, and its robots.txt
allows it), then Wikipedia for a team the league doesn't list (out of state, a college). A college
opponent (a team waiting on an SJU or CSB game) is looked up by its athletics article: its athletics site's logo first
(SIDEARM's CDN, the file its home page names), else the article's (learning-loops 26). A co-op with no page of its
own takes its first school's logo, and the report says so (the agent's default, 2026-11-09). Check 1 is here: the
page's title names the team's school, word for word both ways. The logos go on one sheet for a helper on the cheap
model, who answers yes, no or unsure for each (sources/models/team-logo.md, check 2; its eval is
check_team_logos.py).

`keep`, a step of `morning.py finish`, puts live each logo the helper said yes to: cut off its white box, cleaned and lit
(clean_logo.py, game-card 28; the helpers judge whose logo it is, not its cut), saved once in Storage
(places/teams/<id>/logo-<hash>.png), its colors read from it, and the team updated, which shows its games
(private.team_logo_changed). Each logo put live is a report line saying how to take it down, and each team still
waiting is one saying why.

  python3 sources/scripts/team_logos.py prepare
  python3 sources/scripts/team_logos.py keep --dry-run
  python3 sources/scripts/team_logos.py prepare --runs night --teams uw-whitewater,wooster   (the night's, then keep --runs night)
  python3 sources/scripts/team_logos.py --selftest
"""

import argparse, hashlib, html as htmllib, io, json, re, sys, tempfile, time, urllib.error, urllib.parse, urllib.request
from collections import Counter
from datetime import date, datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402  (the polite fetch)
from batch import json_lines  # noqa: E402
from db import DbError  # noqa: E402
from game_watch import COLLEGE, SIDEARM_LIST  # noqa: E402  (an SJU or CSB source: its opponents are colleges)
from two_checks import agree, record_rest  # noqa: E402

MAX = 6        # teams looked up a morning: about 5 league reads each, a second apart
SIDE = 512     # the card draws 64 pt, 192 px on a 3x phone; 512 leaves room (game-card 17's first pass)
TILE = 300     # a logo's square on the sheet
LEAGUE = "https://www.mshsl.org"
LEAGUE_LOGO = re.compile(r'src="(/sites/default/files/styles/[^/"]+/public/logos/[^"]+)"')
BOUND = "https://www.gobound.com/mn/schools/"
BOUND_GAME = re.compile(r"https?://(?:www\.)?gobound\.com/direct/comps/[a-z0-9]+/show$")  # a game's own page on Bound
BOUND_BRAND = "/brand/"  # Bound's own picture, on a page for a school it doesn't have
WIKI = "https://en.wikipedia.org/w/api.php"
WIKIDATA = "https://www.wikidata.org/w/api.php"  # an article's official website (P856)
WIKI_GAP = 4   # Wikipedia answered 429 after five quick lookups (find_wiki.py, 2026-10-20)
WIKI_TRIES = 2    # a lookup Wikipedia tells to slow down is tried once more
WIKI_BACKOFF = 15  # seconds to wait when its 429 names no Retry-After
WIKI_LOGO = re.compile(r"logo|mascot|athletic|wordmark|emblem", re.I)
# Words a school's name carries beside its own: "Becker High School" names Becker.
GENERIC = {"high", "school", "schools", "secondary", "university", "college", "senior", "junior", "hs", "sr", "jr", "area", "public", "community", "academy",
           "the", "of", "and"}


def words(text):
    """"Saint Cloud" and "St. Cloud" are the same words, "H.S." is one, and "UW-" is the University of Wisconsin."""
    text = re.sub(r"\bh\.\s*s\.", "hs", re.sub(r"\bsaint\b", "st", re.sub(r"\buw\b", "university wisconsin", str(text or "").lower())))
    return set(re.findall(r"[a-z0-9]+", text)) - {"the", "of"}


def names(title, name, town=""):
    """Check 1: the page's title names this school and no other. Every word of the name is in the title or the
    school's town ("Heritage Christian Academy Maple Grove" is Heritage Christian Academy, in Maple Grove), and
    every word of the title is the name's: "Minnesota River Valley Academy" is not Minnesota River, and "Lakeville
    North", in Lakeville, is not North-Tartan's first school."""
    want = words(name)
    return bool(want) and want <= words(title) | words(town) and words(title) - GENERIC <= want


def athletics(title, name):
    """A college's athletics article names the school and adds only its nickname: "Wisconsin–Stevens Point Pointers" is
    UW-Stevens Point's, "Wooster Fighting Scots" Wooster's. The university's own article (nothing added), a branch campus
    ("University of Wisconsin–Platteville Baraboo Sauk County"), another school ("Wooster School") and a town
    ("Wooster, Ohio") are not."""
    want, extra = words(name) - GENERIC, words(title) - words(name)
    return ("," not in title and not title.startswith("University of ") and bool(want) and want <= words(title)
            and bool(extra) and not extra & GENERIC)


def first_school(name):
    """A co-op's first school: "Becker-Big Lake" is Becker's. One name with no hyphen is its own."""
    first = re.split(r"\s*-\s*", name)[0].strip()
    return first if first != name.strip() else None


# --- Which teams ----------------------------------------------------------------------------------------------------

def todo(db, today, most=MAX, only=None):
    """The teams with no logo and a game waiting, rotated by the day; each with its waiting games' sports, and whether
    it plays SJU or CSB (a college). `only`: just these team ids (the night's logo Misses, learning-loops 26)."""
    # A game already played waits for no one: its team would take a morning's lookup for nothing (game-card 31).
    games = db.rest("GET", "club_events?select=team_ids,sport,source_url,source_name&status=eq.waiting_logo&kind=eq.event&cancelled_at=is.null"
                    f"&event_date=gte.{today.isoformat()}") or []
    rows = db.rest("GET", "teams?select=id,name,logo_refused&logo_url=is.null") or []
    bare, refused = {t["id"]: t["name"] for t in rows}, {t["id"]: t.get("logo_refused") or [] for t in rows}
    sports, games_at, college = {}, {}, set()
    for g in games:
        for t in g.get("team_ids") or []:
            if t in bare and (only is None or t in only):
                if COLLEGE.match(g.get("source_name") or ""):
                    college.add(t)
                sports.setdefault(t, Counter())[re.sub(r"\s*·.*$", "", g.get("sport") or "")] += 1
                if BOUND_GAME.match(g.get("source_url") or ""):
                    games_at.setdefault(t, []).append(g["source_url"])
    ids = sorted(sports)
    start = today.toordinal() % len(ids) if ids else 0
    picked = (ids[start:] + ids[:start])[:most]
    return [{"id": t, "name": bare[t], "refused": refused[t], "sports": [s for s, _ in sports[t].most_common() if s],
             "games_at": sorted(set(games_at.get(t, []))), "college": t in college}
            for t in picked] + (wrong_ones(db, today) if only is None else []), len(ids) - len(picked)


def wrong_ones(db, today, most=2):
    """The teams whose logo the logo check calls wrong or cut (logo-cutouts 11): it stays up, so their games still
    show, until their own is found here. Tried once a month each."""
    import logo_check
    bad = logo_check.to_replace(db, "team", today)
    if not bad:
        return []
    ids = ",".join(f'"{s[5:]}"' for s in sorted(bad))
    rows = db.rest("GET", f"teams?select=id,name,logo_url,logo_refused&id=in.({urllib.parse.quote(ids)})&order=id") or []
    return [{"id": t["id"], "name": t["name"], "refused": t.get("logo_refused") or [], "sports": [], "games_at": [],
             "college": False, "replaces": t["logo_url"]}
            for t in rows if t["logo_url"] == bad[f"team:{t['id']}"]][:most]


# --- Where each logo is ---------------------------------------------------------------------------------------------

def league_search(query, get=run.fetch):
    """The league's schools named like `query`: [(path, name)], from its own search."""
    _, page = get(f"{LEAGUE}/schools?{urllib.parse.urlencode({'name': query})}")
    page = page[page.find("views-exposed-form-schools-list"):]
    found = re.findall(r'<a[^>]+href="(/schools/[a-z0-9-]+)"[^>]*>\s*(?:<[^>]+>\s*)*([^<]+?)\s*<', page)
    return list(dict.fromkeys((p, re.sub(r"\s+", " ", n)) for p, n in found))


def league_page(page):
    """A league school page's name, logo, nickname, colors and town."""
    text = run.to_text(page)
    h1 = re.search(r"<h1[^>]*>(.*?)</h1>", page, re.S)
    title = " ".join(re.sub(r"<[^>]+>", " ", h1.group(1)).split()) if h1 else ""
    if not title:
        t = re.search(r"<title>([^<|]+)", page)
        title = t.group(1).strip() if t else ""
    logo = LEAGUE_LOGO.search(page)
    nick, colors = re.search(r"Nickname:\s*([^\n]+)", text), re.search(r"School Colors:\s*([^\n]+)", text)
    town = re.search(r"\n([A-Z][A-Za-z .'-]+),\s*\n\s*MN\b", text)
    site = re.search(r'<a href="(https?://[^"]+)"[^>]*class="school-intro__link"', page)
    return {"title": title, "logo": urllib.parse.urljoin(LEAGUE, logo.group(1).replace("&amp;", "&")) if logo else None,
            "nickname": nick.group(1).strip() if nick else "", "colors": colors.group(1).strip() if colors else "",
            "town": town.group(1).strip() if town else "", "site": htmllib.unescape(site.group(1)) if site else ""}


def from_league(team, get=run.fetch):
    """The team's school page on the league's site, or its first school's for a co-op the league doesn't list; None
    when neither is there. Searches by the name, the co-op's first school, then the name's first two words (the
    league's search wants the start of its own name: "Heritage Christian", not "... Maple Grove")."""
    name, first = team["name"], first_school(team["name"])
    tried = set()
    for query in dict.fromkeys(q for q in (name, first, " ".join(name.split()[:2])) if q):
        for path, listed in league_search(query, get):
            # Read only a page whose listed name could pass check 1 (every word of it the team's; the town is on the
            # page): each page is a second of the league's time.
            fits = lambda n: n and words(listed) - GENERIC <= words(n)
            if path in tried or not (fits(name) or fits(first)):
                continue
            tried.add(path)
            _, page = get(LEAGUE + path)
            p = league_page(page)
            own = names(p["title"], name, p["town"])
            if own or (first and names(p["title"], first, p["town"])):
                return {**p, "page": LEAGUE + path, "source": "the state league", "coop": None if own else p["title"]}
    return None


def ordered(text):
    """A name's words in order, "Saint" as "St.", generic words out: "Alexandria Area High School" is [alexandria]."""
    text = re.sub(r"\bh\.\s*s\.", "hs", re.sub(r"\bsaint\b", "st", str(text or "").lower()))
    return [w for w in re.findall(r"[a-z0-9]+", text) if w not in GENERIC]


def from_bound(school, read=lambda url: run.firecrawl(url, fmt="rawHtml")):
    """The logo the school shows on Bound, the app its teams post on (Jesse, 2026-11-09: "can we source from the bound
    app"), for a school the league's page has proved: a town can have several schools, so the logo must be that one
    school's. Its page sits at the school's name run together ("Mankato East High School": mankatoeast) and is
    titled "Bound | Mankato East Cougars High School Athletics and Activities": it counts only when that is the
    league's school with the league's nickname, word for word. One Firecrawl credit (Bound refuses our own fetch);
    None when Bound has no page for it."""
    slug = "".join(ordered(school["title"]))
    if not slug:
        return None
    page = read(BOUND + slug)
    t = re.search(r"<title>(.*?)</title>", page, re.S)
    og = (re.search(r'property="og:image"\s+content="([^"]+)"', page) or re.search(r'content="([^"]+)"\s+property="og:image"', page)
          or re.search(r'og:image"\s+content="([^"]+)"', page))
    title = re.sub(r"^\s*Bound\s*\|\s*|\s*Athletics and Activities\s*$", "", htmllib.unescape(t.group(1)) if t else "")
    if not og or BOUND_BRAND in og.group(1) or ordered(title) != ordered(school["title"]) + ordered(school["nickname"]):
        return None
    return {"logo": htmllib.unescape(og.group(1)), "page": BOUND + slug}


def from_bound_game(team, read=lambda url: run.firecrawl(url, fmt="rawHtml")):
    """The logo a waiting game's own page on Bound shows beside the team, for a team the league and Wikipedia
    don't list: a co-op with a name of its own ("North Wright County", "Minnesota River") has no school page, but
    each of its games on Bound draws its logo, alt "North Wright County Logo". Check 1 here: that alt is the team's
    name, word for word. One Firecrawl credit, only for a team the other sources missed (BP app game-card 31)."""
    for url in team.get("games_at", [])[:1]:
        page = read(url)
        for alt, src in ((htmllib.unescape(a), htmllib.unescape(s)) for s, a in
                         re.findall(r'<img[^>]*src="([^"]+)"[^>]*alt="([^"]+) Logo"', page)):
            if ordered(alt) == ordered(team["name"]) and BOUND_BRAND not in src:
                return {"title": alt, "logo": src, "nickname": "", "colors": "", "town": "", "page": url,
                        "source": "Bound", "coop": None}
    return None


def wiki(params, opener=urllib.request.urlopen, sleep=time.sleep, get=None):
    """Wikipedia's API, 4 s apart. Its robots.txt is for crawlers; the API is how it asks to be read. Wikidata's API goes
    through run.py's polite fetch: its robots.txt disallows /w/ for every agent (measured 2026-12-12), so the fetch
    refuses it (RuntimeError) and official_site finds none. A "slow down"
    (429 or 503) waits as long as it asks, up to a minute, then tries once more: from the cloud routine
    every lookup was answered 429 and skipped, and no logo went live from 2026-11-15 (BP app game-card 30)."""
    api = WIKIDATA if params.get("_api") == "wikidata" else WIKI
    params = {k: v for k, v in params.items() if k != "_api"}
    url = f"{api}?{urllib.parse.urlencode({**params, 'format': 'json', 'maxlag': 5})}"
    if api == WIKIDATA:
        return json.loads((get or run.fetch)(url)[1])
    req = urllib.request.Request(url, headers={"User-Agent": run.UA})
    for attempt in range(WIKI_TRIES):
        sleep(WIKI_GAP)
        try:
            with opener(req, timeout=30) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code not in (429, 503) or attempt == WIKI_TRIES - 1:
                raise
            try:
                wait = int(e.headers.get("Retry-After") or 0)
            except (TypeError, ValueError):
                wait = 0
            sleep(min(max(wait, WIKI_BACKOFF * (attempt + 1)), 60))


def official_site(title, ask=wiki):
    """An article's official website, from its Wikidata item (P856), or None."""
    pages = ask({"action": "query", "prop": "pageprops", "titles": title, "redirects": 1}).get("query", {}).get("pages", {})
    item = next(iter(pages.values()), {}).get("pageprops", {}).get("wikibase_item")
    if not item:
        return None
    try:
        claims = ask({"_api": "wikidata", "action": "wbgetclaims", "entity": item, "property": "P856"}).get("claims", {})
    except RuntimeError:  # the polite fetch's robots refusal
        return None
    site = next((c["mainsnak"].get("datavalue", {}).get("value") for c in claims.get("P856", [])), None)
    return site if isinstance(site, str) and site.startswith("http") else None


SIDEARM_LOGO = re.compile(r"https://[a-z0-9]+\.cloudfront\.net/sidearm\.(?:nextgen\.)?sites/[a-z0-9.-]+/images/logos/site/site\.png")


def from_sidearm_site(site, get=run.fetch):
    """A SIDEARM athletics site's team logo: the file its home page names in og:image, on SIDEARM's CDN
    (images.sidearmdev.com/convert?url=<the cloudfront file>). The site's own /images/ is robots-disallowed, so only the
    CDN's copy is read. None for a site that isn't SIDEARM's."""
    return sidearm_logo(get(site)[1])


def sidearm_logo(page):
    og = (re.search(r'property="og:image"\s+content="([^"]+)"', page) or re.search(r'content="([^"]+)"\s+property="og:image"', page))
    wrapped = re.match(r"https://images\.sidearmdev\.com/convert\?url=([^&]+)", htmllib.unescape(og.group(1))) if og else None
    url = urllib.parse.unquote(wrapped.group(1)) if wrapped else ""
    return url if SIDEARM_LOGO.fullmatch(url) else None


def sidearm_listed(today, get=run.fetch):
    """SIDEARM's games list (the one game_watch.py reads) from 2 days back to 2 ahead, all it keeps (read 2026-12-12:
    Dec 9 to 14 held games, Dec 8 and 15 none), in 12-hour reads: a Saturday's whole day is past the reader's 2 MB."""
    out, start = [], datetime(today.year, today.month, today.day) - timedelta(days=2)
    for h in range(0, 5 * 24, 12):
        a, b = start + timedelta(hours=h), start + timedelta(hours=h + 12, seconds=-1)
        try:
            got = json.loads(get(f"{SIDEARM_LIST}?livestats=1&start_date={a:%Y-%m-%dT%H:%M:%SZ}&end_date={b:%Y-%m-%dT%H:%M:%SZ}")[1])
            out += got.get("data") or []
        except Exception as e:  # one window not read: the rest still name sites
            print(f"[logos] SIDEARM's list from {a:%b %-d %H:%M} not read: {' '.join(str(e).split())[:100]}")
    return out


def from_sidearm_list(team, listed, get=run.fetch):
    """A college's athletics site as SIDEARM's games list names it, and that site's logo (learning-loops 29: Wikidata
    names Trine's university site, trine.edu, not trinethunder.com). Every game naming the team must be one school's
    (New York's St. John's and Minnesota's Saint John's both answer to "Saint John's"); its own home games come first,
    as its own record names its own site, then its away games (a host's record can name another site: SJU's game at
    UWSP's invite names UWSP's page as Trine's). Only a site's home page is read, and only one whose title names the
    team (check 1) and whose og:image is SIDEARM's CDN file counts. None when no game names a site that passes."""
    hits = [(x, side) for x in listed for side in ("home_team", "away_team")
            if names((x.get(side) or {}).get("name") or "", team["name"])]
    if len({x[side].get("school_global_id") for x, side in hits}) != 1:
        return None
    hits.sort(key=lambda h: not (h[1] == "home_team" and h[0].get("school_id") == h[0]["home_team"].get("school_global_id")))
    roots = (urllib.parse.urlsplit((x[side].get("website") or "").strip()) for x, side in hits)
    for site in dict.fromkeys(f"https://{u.netloc}/" for u in roots if u.netloc):
        try:
            _, page = get(site)
        except Exception as e:  # a site that won't answer: the next one the list names
            print(f"[logos] {site} not read: {' '.join(str(e).split())[:100]}")
            continue
        t = re.search(r"<title>(.*?)</title>", page, re.S | re.I)
        title = " ".join(htmllib.unescape(t.group(1)).split()) if t else ""
        logo = sidearm_logo(page)
        if logo and words(team["name"]) - GENERIC <= words(title):
            return {"title": title, "logo": logo, "nickname": "", "colors": "", "town": "", "page": site,
                    "source": "its athletics site", "coop": None}
    return None


def from_school_site(p, get=run.fetch):
    """The last source for any team (learning-loops 29): its school's own site (the league page's link to it, or the
    school article's official website on Wikidata), whose home page shows an image named a logo and the team's
    nickname or school ("Huskies Logo2 (OFFICIAL).png" on northlakesacademy.org); its largest copy. A logo named only
    "logo" is the school's own mark, not the team's. With no such image, the header's logo
    (header_logo, its mark alone: mark_of), else the site's home-screen icon (home_icon). None when there is no site or
    none of them."""
    if not p.get("site"):
        return None
    _, page = get(p["site"])
    said = [set(ordered(n)) for n in (p.get("nickname"), p.get("title")) if ordered(n)]
    for tag in re.findall(r"<img\b[^>]*>", page, re.I):
        urls = re.findall(r'https?://[^\s"\'<>]+', tag) + [urllib.parse.urljoin(p["site"], u)
                                                           for u in re.findall(r'\bsrc="([^"]+)"', tag)]
        for url in reversed(urls):  # a srcset's last copy is its largest
            name = urllib.parse.unquote(urllib.parse.urlsplit(url).path.rsplit("/", 1)[-1]).lower()
            if "logo" in name and any(w <= set(re.findall(r"[a-z0-9]+", name)) for w in said):
                return {"logo": htmllib.unescape(url), "page": p["site"], "source": "its school's site"}
    header, icon = header_logo(page, p["site"]), home_icon(page, p["site"])
    return (header or icon) and {"logo": header or icon, "page": p["site"], "source": "its school's site",
                                 "header": bool(header), "icon": icon}


def header_logo(page, site):
    """The first image on the site's own home page named a logo, which is its header's (partners' come further down):
    None when another site holds it."""
    host = lambda u: urllib.parse.urlsplit(u).netloc.lower().removeprefix("www.")
    for tag in re.findall(r"<img\b[^>]*>", page, re.I):
        src = re.search(r'\bsrc="([^"]+)"', tag)
        url = src and urllib.parse.urljoin(site, htmllib.unescape(src.group(1)))
        name = url and url.split("?")[0].rsplit("/", 1)[-1].lower()
        if name and "logo" in name and not name.endswith(".svg"):
            return url if host(url) == host(site) else None
    return None


def mark_of(im):
    """A header logo's mark, without the school's name set beside it (Heritage Christian's oval, BP app backlog 117): the
    left part, up to the first empty columns past half its height. None when what is left is still a line of words, or
    too small to draw at 4x."""
    im = trimmed(im.convert("RGBA"))
    alpha = im.getchannel("A").point(lambda a: 255 if a > 20 else 0)
    if im.width > 1.6 * im.height:
        empty = [alpha.crop((x, 0, x + 1, im.height)).getbbox() is None for x in range(im.width)]
        gap = next((x for x in range(im.height // 2, im.width) if empty[x]), None)
        if gap:
            im = im.crop((0, 0, gap, im.height))
            im = im.crop(im.getchannel("A").getbbox())
    return im if im.width <= 1.6 * im.height and im.height >= 100 else None


def home_icon(page, site, least=120):
    """The site's largest home-screen icon (apple-touch-icon) of `least` px or more: the school's mark, drawn square and
    alone (Heritage Christian's eagle, BP app backlog 117: its header's file is its seal and its name side by side).
    None for a smaller one, or one that names no size. The two helpers judge it, so a district's or a site builder's
    goes no further."""
    icons = []
    for tag in re.findall(r"<link\b[^>]*>", page, re.I):
        at = dict(re.findall(r"""([a-z-]+)\s*=\s*["']([^"']*)["']""", tag, re.I))
        size = re.match(r"(\d+)x\1$", at.get("sizes", ""), re.I)
        if "apple-touch-icon" in at.get("rel", "").lower() and at.get("href") and size and int(size.group(1)) >= least:
            icons.append((int(size.group(1)), urllib.parse.urljoin(site, htmllib.unescape(at["href"]))))
    return max(icons)[1] if icons else None


def nickname_in(title, name):
    """What an athletics article's title adds to its school's name: "Pioneers" in "UW-Platteville Pioneers"."""
    return " ".join(w for w in re.split(r"[\s–-]+", title) if words(w) - words(name))


def from_infobox(name, university, ask=wiki):
    """The athletics article a university's infobox names as its nickname: its link ("[[Transylvania Pioneers|Pioneers]]"),
    or the school and the nickname for one with no link ("Thunder": "Trine Thunder"), and the colors it gives; (None, "")
    when that is no athletics title of this school."""
    if not university:
        return None, ""
    text = ask({"action": "parse", "page": university, "prop": "wikitext", "section": 0, "redirects": 1}
               ).get("parse", {}).get("wikitext", {}).get("*", "")
    said = re.search(r"^\s*\|\s*(?:sports_)?nickname\s*=\s*(.+)$", text, re.M)
    if not said:
        return None, ""
    plain = lambda m: re.sub(r"<ref.*|\{\{.*|\[\[|\]\]", "", m.group(1)).strip() if m else ""
    link = re.match(r"\[\[([^|\]]+)", said.group(1).strip())
    title = link.group(1).strip() if link else f"{name} {plain(said)}"
    return (title, plain(re.search(r"^\s*\|\s*colors\s*=\s*(.+)$", text, re.M))) if athletics(title, name) else (None, "")


def from_wikipedia(team, ask=wiki, get=run.fetch):
    """The team's school's article on Wikipedia, when its title passes check 1, and its first image named like a
    logo; None when there is none. A college team's is its athletics article, and its athletics site's logo comes
    first (learning-loops 26: a university's article shows a seal)."""
    fits, said = (athletics, "athletics") if team.get("college") else (names, "school")
    hits = ask({"action": "query", "list": "search", "srsearch": f"{team['name']} {said}", "srlimit": 5})["query"]["search"]
    title, shades = next((h["title"] for h in hits if fits(h["title"], team["name"])), None), ""
    if not title and team.get("college"):
        title, shades = from_infobox(team["name"], next((h["title"] for h in hits if names(h["title"], team["name"])), None), ask)
    if not title:
        return None
    # What the helper checks a picture with no words by: crossed pickaxes alone name no school (backlog 172).
    told = {"nickname": nickname_in(title, team["name"]) if team.get("college") else "", "colors": shades, "town": ""}
    site = official_site(title, ask) if team.get("college") else None
    try:
        logo = site and from_sidearm_site(site, get)
    except Exception as e:  # a site that won't answer: the article's logo
        print(f"[logos] {site} not read: {' '.join(str(e).split())[:100]}")
        logo = None
    if logo:
        return {"title": title, "logo": logo, **told, "page": site, "source": "its athletics site", "coop": None}
    files = [f for f in ask({"action": "parse", "page": title, "prop": "images", "redirects": 1}).get("parse", {}).get("images", [])
             if WIKI_LOGO.search(f) and "commons-logo" not in f.lower()]
    if not files:  # no logo here: the school's own site, the last source, from the article's Wikidata item
        site = site or official_site(title, ask)
        return site and {"title": title, "logo": None, **told, "site": site,
                         "page": site, "source": "its school's site", "coop": None}
    info = next(iter(ask({"action": "query", "titles": "File:" + files[0], "prop": "imageinfo", "iiprop": "url",
                          "iiurlwidth": SIDE})["query"]["pages"].values()))["imageinfo"][0]
    return {"title": title, "logo": info.get("thumburl") or info["url"], **told,
            "page": f"https://en.wikipedia.org/wiki/{urllib.parse.quote(title.replace(' ', '_'))}",
            "source": "Wikipedia", "coop": None}


# --- The logo itself ------------------------------------------------------------------------------------------------

def trimmed(im):
    """The logo cut to its own edges (its see-through border, or the white one it sits on) and fitted in SIDE px."""
    from PIL import Image, ImageOps
    im = im.convert("RGBA")
    alpha = im.getchannel("A")
    box = alpha.point(lambda a: 255 if a > 16 else 0).getbbox()
    if alpha.getextrema()[0] > 250:  # no see-through part: trim the white around it
        flat = Image.new("RGB", im.size, "white")
        flat.paste(im, mask=alpha)
        box = ImageOps.invert(flat.convert("L")).point(lambda v: 255 if v > 24 else 0).getbbox()
    im = im.crop(box or (0, 0, *im.size))
    im.thumbnail((SIDE, SIDE), Image.LANCZOS)
    return im


def colors(image, most=3, floor=0.04):
    """Up to three colours from a team's logo, most used first: BP app references/team-follow/team_colors.py, copied
    here as the cloud can't see that folder. See-through pixels and the white a logo sits on are skipped, near shades
    merge, and a colour under 4% of the logo's ink is dropped, so a thin outline never becomes a team colour."""
    image = image.convert("RGBA")
    image.thumbnail((160, 160))
    raw = image.tobytes()
    pixels = [tuple(raw[i:i + 4]) for i in range(0, len(raw), 4)]
    sums, counts = {}, Counter()
    for r, g, b, a in pixels:
        if a < 128 or min(r, g, b) > 235:
            continue
        key = (r // 32, g // 32, b // 32)
        counts[key] += 1
        s = sums.setdefault(key, [0, 0, 0, 0])
        s[0] += r; s[1] += g; s[2] += b; s[3] += 1
    total, picked = sum(counts.values()), []
    for key, n in counts.most_common():
        if n / total < floor or len(picked) == most:
            break
        r, g, b, c = sums[key]
        rgb = (r // c, g // c, b // c)
        if any(sum((x - y) ** 2 for x, y in zip(rgb, seen)) < 48 ** 2 for seen in picked):
            continue
        picked.append(rgb)
    return ["#%02X%02X%02X" % rgb for rgb in picked]


def png(im):
    out = io.BytesIO()
    im.save(out, "PNG", optimize=True)
    return out.getvalue()


def sheet(teams, folder, name="sheet"):
    """One sheet of the logos, each under its key and team, and the batch file the helper reads with it. Each team
    is {key, file, name, logo_of, coop, nickname, colors_said, town, sports, source}."""
    from PIL import Image, ImageDraw
    import place_photos
    cols = min(len(teams), 3)
    rows = (len(teams) + cols - 1) // cols
    im = Image.new("RGB", (cols * TILE + 20, rows * (TILE + 50) + 10), "white")
    d, f = ImageDraw.Draw(im), place_photos.font(20)
    path = folder / f"{name}.png"
    lines = [f"Sheet: {path}", ""]
    for i, t in enumerate(teams):
        x, y = (i % cols) * TILE + 10, (i // cols) * (TILE + 50) + 10
        place_photos.label(d, (x, y), f"{t['key']} · {t['name']}", f, TILE - 12)
        logo = Image.open(t["file"]).convert("RGBA")
        logo.thumbnail((TILE - 20, TILE - 20))
        im.paste(logo, (x + (TILE - 10 - logo.width) // 2, y + 36 + (TILE - 20 - logo.height) // 2), logo)
        lines.append(json.dumps({"team": t["key"], "name": t["name"], "logo_of": t["logo_of"],
                                 **({"co_op": f"{t['name']} plays as one team; this is its first school's logo"}
                                    if t.get("coop") else {}),
                                 **{k: t[k] for k in ("nickname", "town", "sports") if t.get(k)},
                                 **({"colors": t["colors_said"]} if t.get("colors_said") else {}),
                                 "from": t["source"]}, ensure_ascii=False))
    im.save(path)
    (folder / f"{name.replace('sheet', 'batch')}.txt").write_text("\n".join(lines) + "\n")
    return path


# --- The two steps --------------------------------------------------------------------------------------------------

def shows_already(im, url):
    """Is the logo found the very picture the team shows now? Then it replaces nothing."""
    from PIL import Image
    import logo_check, place_photos
    try:
        now = Image.open(io.BytesIO(logo_check.fetch(url)))
    except Exception:  # gone or not read: anything found is better
        return False
    look = lambda i: place_photos.dhash(place_photos.drawn(i))
    return place_photos.same_picture(look(im), look(now))


def prepare(folder, db, today, league=from_league, wikipedia=from_wikipedia, bound=from_bound, game=from_bound_game,
            college=None, school=from_school_site, grab=None, only=None):
    """Looks up today's teams, keeps each logo that passes check 1 (trimmed) and lays them out for the helper.
    Writes folder/found.json: the teams to check, and the ones not found with why. A college team's athletics site
    from SIDEARM's games list comes first (`college`; the list is read once, only when a college team is looked up)."""
    from PIL import Image
    import functools, place_photos
    grab = grab or place_photos.download
    if college is None:
        listed = functools.cache(lambda: sidearm_listed(today))
        college = lambda t: from_sidearm_list(t, listed())
    for name in READINGS:  # an earlier prepare's answers: its keys were other teams'
        (folder.parent / name).unlink(missing_ok=True)
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    folder.mkdir(parents=True, exist_ok=True)
    teams, later = todo(db, today, only=only)
    found, missed = [], []
    for t in teams:
        try:
            p = league(t)
            if p:  # the school's own logo on Bound first, the league's when Bound has none (Jesse, 2026-11-09)
                try:
                    b = bound(p)
                except Exception as e:  # no credits, Bound down: the league's logo
                    print(f"[logos] {p['title']} not read on Bound: {' '.join(str(e).split())[:120]}")
                    b = None
                if b:
                    p = {**p, **b, "source": "Bound"}
            else:
                p = (t.get("college") and college(t)) or wikipedia(t) or game(t)
        except Exception as e:  # a page that won't answer: tried again another morning
            missed.append({**t, "why": f"its page didn't answer ({' '.join(str(e).split())[:100]})"})
            continue
        if not p:
            missed.append({**t, "why": "no school page names it (league, Wikipedia or its game on Bound)"})
            continue
        if not p["logo"]:  # the last source: its school's own site
            try:
                p = {**p, **(school(p) or {})}
            except Exception as e:
                print(f"[logos] {p.get('site')} not read: {' '.join(str(e).split())[:100]}")
        if p["logo"] and p["logo"] in t.get("refused", []):  # taken down before: never put back on its own
            missed.append({**t, "why": f"{p['title']}'s page shows the logo taken down before"})
            continue
        if not p["logo"]:
            missed.append({**t, "why": f"{p['title']}'s page has no logo"})
            continue
        raw = folder / f"{t['id']}-raw.png"
        try:
            grab(p["logo"], raw)
        except Exception as e:
            missed.append({**t, "why": f"its logo wouldn't download ({' '.join(str(e).split())[:100]})"})
            continue
        im = mark_of(Image.open(raw)) if p.get("header") else trimmed(Image.open(raw))
        raw.unlink()
        if im is None:  # the header is only words: the site's home-screen icon
            if not p.get("icon") or p["icon"] in t.get("refused", []):
                missed.append({**t, "why": f"{p['title']}'s site shows only its name in words"})
                continue
            try:
                grab(p["icon"], raw)
            except Exception as e:
                missed.append({**t, "why": f"its logo wouldn't download ({' '.join(str(e).split())[:100]})"})
                continue
            p["logo"], im = p["icon"], trimmed(Image.open(raw))
            raw.unlink()
        if t.get("replaces") and shows_already(im, t["replaces"]):
            missed.append({**t, "why": f"{p['title']}'s page shows the logo it has now", "confirmed": True})
            continue
        dest = folder / f"{t['id']}.png"
        dest.write_bytes(png(im))
        found.append({**t, "key": f"t{len(found) + 1}", "file": str(dest), "logo_of": p["title"], "coop": p["coop"],
                      "nickname": p["nickname"], "colors_said": p["colors"], "town": p["town"], "page": p["page"],
                      "logo_url": p["logo"], "source": p["source"], "hex": colors(im)})
    if found:
        sheet(found, folder)
    (folder / "found.json.new").write_text(json.dumps({"today": str(today), "teams": found, "missed": missed, "later": later},
                                                  indent=1, ensure_ascii=False))
    (folder / "found.json.new").replace(folder / "found.json")  # whole or not at all
    print(f"[logos] {len(found)} logos to check, {len(missed)} teams not found, {later} for another morning"
          + (f" ({folder / 'batch.txt'})" if found else ""))
    return found


# The helper's two readings of the sheet: a logo goes live only on two yeses. One reading in about 20 says yes to a
# logo its own words had just ruled out ("SF is St. Francis, not St. Cloud"); two readings together never have.
READINGS = ("logos.jsonl", "logos-2.jsonl")


def answers_in(text):
    """The helper's JSON lines, by team key; a line that isn't one is skipped."""
    out = {}
    for a in json_lines(text):
        if isinstance(a.get("team"), str):
            out[a["team"]] = a
    return out


def said_yes(reading):
    """Only a plain yes, punctuation and case aside: "Yes, but…", "agree" or "true" are no yes for a logo."""
    return re.sub(r"[^\w\s]", "", str(reading.get("answer") or "")).strip().lower() == "yes"


def doubt(said, item=None, record=None):
    """None when both readings say yes (Two-checks' `both` rule); else the reading that doesn't, a missing one too.
    `record` gets the settle's split row, `item` naming the team."""
    yes = [said_yes(a) for a in said]
    if agree("Is this logo the team's own?", item, [lambda q, i, y=y: y for y in yes], agent="team logos",
             record=record) is True:
        return None
    return said[yes.index(False)]


def keep(run_, dry_run=False):
    """Each logo with both yeses goes live; every team looked up today is one report line. Kept as the step's lines,
    so a finish run again neither writes nor reports twice. Anything that breaks is one line: finish catches only a
    database error, and a lost morning report costs more than a logo a day late."""
    try:
        return kept_lines(run_, dry_run)
    except Exception as e:
        return [f"[morning] team logos failed: {' '.join(str(e).split())[:200]}"]


def take_down(t):
    """The migration line that takes a logo down and keeps it down: the morning never puts back a logo refused."""
    q = lambda v: "'" + str(v).replace("'", "''") + "'"
    return (f"update public.teams set logo_url = null, color = null, colors = null, logo_refused = "
            f"array_append(logo_refused, {q(t['logo_url'])}) where id = {q(t['id'])};")


def own_file(db, team, path, data, source):
    """A team's own flat file beside its live one (the private place-sources/teams/<id>/), named by the logo made from
    it: a better shine is made from this file, never from a lit one. 53 teams' were gone when the shine greyed white
    (BP app logo-cutouts 12)."""
    name = f"place-sources/teams/{team}/{Path(path).stem}"
    from place_logos import put
    put(db, f"{name}-theirs.png", data, "image/png")
    put(db, f"{name}.json", json.dumps({"live": path, "from": source}).encode(), "application/json")


def kept_lines(run_, dry_run):
    folder = run_.folder / "logos"
    if not (folder / "found.json").exists():
        return []
    done = run_.part(f"logos/kept{'-dry-run' if dry_run else ''}.json")
    if done.saved is not None:
        return done.saved
    found = json.loads((folder / "found.json").read_text())
    readings = [answers_in(f.read_text() if f.exists() else "") for f in (run_.folder / n for n in READINGS)]
    lines, splits = [], []
    for t in found["teams"]:
        said = [r.get(t["key"]) or {} for r in readings]
        whose = f"{t['logo_of']}'s, as its first school" if t.get("coop") else t["logo_of"]
        no = doubt(said, t["key"], splits.append)
        if no is not None:
            why = (f"the check said {no['answer']}: {no.get('why', '')}".rstrip(": ") if no.get("answer")
                   else "the check gave no answer")
            lines.append(f"- Still waiting on a logo: {t['name']}: {whose} from {t['source']}, {why}")
            continue
        try:  # a white box shows its box on a game's page (game-card 26): a logo that can't be cleaned waits
            from PIL import Image
            import clean_logo
            im, did = clean_logo.clean(Image.open(t["file"]))
            data = png(im)
        except Exception as e:  # numpy missing, a file that won't decode, nothing left after the cut
            lines.append(f"- Still waiting on a logo: {t['name']}: {whose} from {t['source']}, its logo couldn't be "
                         f"cleaned ({' '.join(str(e).split())[:120]})")
            continue
        try:
            if not dry_run:
                path = f"places/teams/{t['id']}/logo-{hashlib.sha1(data).hexdigest()[:10]}.png"
                try:
                    run_.db.storage_put(path, data, "image/png")
                except DbError as e:  # there already from a finish run again: same bytes, same name
                    if "Duplicate" not in str(e.body) and "already exists" not in str(e.body):
                        raise
                own_file(run_.db, t["id"], path, Path(t["file"]).read_bytes(), t["logo_url"])
                url = f"{run_.db.url}/storage/v1/object/public/{path}"
                there = f"eq.{urllib.parse.quote(t['replaces'], safe='')}" if t.get("replaces") else "is.null"
                took = run_.db.rest("PATCH", f"teams?id=eq.{urllib.parse.quote(t['id'])}&logo_url={there}&select=id",
                                    {"logo_url": url, "color": t["hex"][0] if t["hex"] else None,
                                     "colors": t["hex"] or None}, prefer="return=representation")
                if not took:  # it got a logo another way since prepare: that one stays
                    lines.append(f"- Logo already there: {t['name']} has one now, so the one found was left out")
                    continue
        except DbError as e:
            lines.append(f"[morning] team logo for {t['name']} failed: {' '.join(str(e).split())[:200]}")
            continue
        lines.append(f"- Logo live: {t['name']}, {whose} from {t['source']} ({t['page']}); its page names it and both readings "
                     f"said yes; {', '.join(did)}. Wrong? Take it down with a migration: {take_down(t)}" + (" (dry run: nothing written)" if dry_run else ""))
    lines += [f"- {'Logo right after all' if m.get('confirmed') else 'Keeps the logo called wrong' if m.get('replaces') else 'Still waiting on a logo'}: {m['name']}: {m['why']}"
              for m in found["missed"]]
    if not dry_run:
        import logo_check
        for t in found["teams"] + found["missed"]:
            if t.get("replaces"):
                (logo_check.confirmed(run_.db, f"team:{t['id']}", t["replaces"]) if t.get("confirmed")
                 else logo_check.tried(run_.db, f"team:{t['id']}", t["replaces"], found["today"]))
    if found.get("later"):
        lines.append(f"- Still waiting on a logo: {found['later']} more teams, looked up on another morning")
    if not dry_run:
        record_rest(run_.db, splits)
    done.save(lines)
    return lines


# --- Self-test ------------------------------------------------------------------------------------------------------

def selftest():
    from PIL import Image, ImageDraw
    from morning_run import Run, FakeDb
    checks = []
    ok = lambda cond, why: checks.append((bool(cond), why))
    order = lambda lines: sorted(lines, key=lambda ln: ("Logo live" not in ln, "Shanley" not in ln))

    ok(names("Mankato East High School", "Mankato East", "Mankato"), "a school's page names it")
    ok(names("Heritage Christian Academy", "Heritage Christian Academy Maple Grove", "Maple Grove"),
       "a name that carries its town is the school in that town")
    ok(names("Long Prairie-Grey Eagle H.S.", "Long Prairie-Grey Eagle", "Long Prairie"), "a hyphen is a space, H.S. a high school")
    game = ('<img src="https://cdn/nwc-Large.png" alt="North Wright County Logo">'
            '<img src="https://cdn/stc.png" alt="St. Cloud Logo">')
    bg = {"name": "North Wright County", "games_at": ["https://gobound.com/direct/comps/h1/show"]}
    ok((from_bound_game(bg, lambda u: game) or {}).get("logo") == "https://cdn/nwc-Large.png",
       "a co-op's game on Bound: the logo its own name labels")
    ok(from_bound_game({**bg, "name": "North Wright"}, lambda u: game) is None
       and from_bound_game({**bg, "games_at": []}, lambda u: game) is None, "another name, or no game on Bound: nothing")
    ok(not names("Minnesota River Valley Academy", "Minnesota River", "Henderson"), "a longer name is another school")
    ok(not names("Lakeville North High School", "North", "Lakeville"), "the town is no part of the title's own name")
    ok(not names("Elk River High School", "Elk River-Zimmerman", "Elk River"), "one school is not the whole co-op")
    ok(names("Saint Francis High School", "St. Francis"), "Saint is St.")
    ok(names("Legacy Christian Academy", "Legacy Christian", "Andover"), "Academy is a word every school name can carry")
    ok(first_school("Mounds View-Irondale-Roseville") == "Mounds View" and first_school("Shanley") is None,
       "a co-op's first school is the name before its first hyphen")

    db = FakeDb(answers={
        "club_events?": [{"team_ids": ["a", "z"], "sport": "Girls Hockey · JV"}, {"team_ids": ["a", "z"], "sport": "Girls Hockey"},
                         {"team_ids": ["b", "z"], "sport": "Boys Hockey"}, {"team_ids": ["c", "d"], "sport": None}],
        "teams?": [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}, {"id": "c", "name": "C"}, {"id": "d", "name": "D"}]})
    got, later = todo(db, date.fromordinal(5), most=2)
    ok([t["id"] for t in got] == ["b", "c"] and later == 2, "the day picks where the rotation starts")
    ok(todo(db, date.fromordinal(4))[0][0] == {"id": "a", "name": "A", "refused": [], "sports": ["Girls Hockey"], "games_at": [],
                                                 "college": False},
       "a team's sports are its waiting games', level aside")
    ok(all("event_date=gte.0001-01-0" in p for _, p, _ in db.calls if p.startswith("club_events?")), "a game already played is not waited on")

    search = ('<form id="views-exposed-form-schools-list"></form><ul><li><a href="/schools/becker-high-school">'
              '<span>Becker High School</span></a></li><li><a href="/schools/becker-ms">Becker Middle School</a></li></ul>')
    page = ('<title>Becker High School | Schools | MSHSL</title><h1><div>Becker High School</div></h1>'
            '<img src="/sites/default/files/styles/large/public/logos/2023/becker.png?itok=x&amp;y=1">'
            '<p>Nickname: Bulldogs</p><p>School Colors: Blue and Gold</p><p>1 Main St</p><p>Becker,</p><p>MN</p><p>55308</p>')
    asked = []

    def get(url):
        asked.append(url)
        if "?name=Becker-Big" in url:
            return 200, '<form id="views-exposed-form-schools-list"></form>'
        return 200, search if "?name=" in url else page
    p = from_league({"name": "Becker-Big Lake"}, get)
    ok(p and p["coop"] == "Becker High School" and p["nickname"] == "Bulldogs" and p["town"] == "Becker"
       and p["logo"] == "https://www.mshsl.org/sites/default/files/styles/large/public/logos/2023/becker.png?itok=x&y=1",
       "a co-op the league doesn't list takes its first school's page, logo, nickname and town")
    ok(sum("/schools/becker-" in u and "?" not in u for u in asked) == 1, "only a page whose listed name could pass is read")
    ok(from_league({"name": "Becker"}, get)["coop"] is None, "a school's own page is its own")
    ok(from_league({"name": "North Wright County"}, lambda u: (200, '<form id="views-exposed-form-schools-list"></form>')) is None,
       "no page: nothing")

    league = {"title": "Mankato East High School", "nickname": "Cougars"}
    seen = []

    def bound_page(title, image):
        return lambda url: seen.append(url) or (f'<title>Bound | {title}</title><meta property="og:image" content="{image}">')
    b = from_bound(league, bound_page("Mankato East Cougars High School Athletics and Activities", "https://cdn/me-Logo.png?a=1&amp;b=2"))
    ok(b == {"logo": "https://cdn/me-Logo.png?a=1&b=2", "page": "https://www.gobound.com/mn/schools/mankatoeast"}
       and seen == ["https://www.gobound.com/mn/schools/mankatoeast"], "Bound: the league's school, its name run together")
    ok(from_bound(league, bound_page("", "https://x/brand/ogimage.png")) is None, "Bound has no page for it: nothing")
    ok(from_bound({"title": "St. Cloud High School", "nickname": "Crush"},
                  bound_page("St. Cloud Christian Lions High School Athletics and Activities", "https://cdn/scc.png")) is None,
       "another school of the same town on Bound is not this one")
    ok(from_bound({"title": "Alexandria Area High School", "nickname": "Cardinals"},
                  bound_page("Alexandria Cardinals High School Athletics and Activities", "https://cdn/a.png")),
       "Area and High School are no part of the name")

    def ask(params):
        if params.get("list") == "search":
            return {"query": {"search": [{"title": "Shanley Catholic Schools"}, {"title": "Shanley High School"}]}}
        if params["action"] == "parse":
            return {"parse": {"images": ["Commons-logo.svg", "Shanley building.jpg", "Shanley Deacons logo.png"]}}
        return {"query": {"pages": {"1": {"imageinfo": [{"url": "u", "thumburl": "thumb"}]}}}}
    class Slow:  # Wikipedia's 429, then its answer
        def __init__(self, fails):
            self.fails, self.slept = fails, []
        def __call__(self, req, timeout):
            if self.fails:
                self.fails -= 1
                raise urllib.error.HTTPError(req.full_url, 429, "Too Many Requests", {"Retry-After": "7"}, None)
            return io.BytesIO(b'{"ok": 1}')
    slow = Slow(1)
    ok(wiki({}, slow, slow.slept.append) == {"ok": 1} and slow.slept == [WIKI_GAP, 15, WIKI_GAP],
       "a 429 waits as long as it asks (at least the backoff) and tries again")
    slow = Slow(2)
    try:
        wiki({}, slow, slow.slept.append)
        ok(False, "a second 429 gives up")
    except urllib.error.HTTPError as e:
        ok(e.code == 429, "a second 429 gives up, and the team waits for another morning")
    # Wikidata's robots.txt disallows /w/ (its api.php included) for every agent (measured 2026-12-12): its lookups go
    # through run.py's polite fetch, which honours it, and a refusal is no official website.
    asked = []
    def refused(url):
        asked.append(url)
        raise RuntimeError("robots.txt disallows -> switch method to search_snippet")
    try:
        wiki({"_api": "wikidata", "action": "wbgetclaims"}, slow, slow.slept.append, get=refused)
        ok(False, "a Wikidata lookup goes through the polite fetch")
    except RuntimeError:
        ok(asked and asked[0].startswith(WIKIDATA), f"a Wikidata lookup goes through the polite fetch: {asked}")
    page = lambda p: ({"query": {"pages": {"7": {"pageprops": {"wikibase_item": "Q7"}}}}} if p.get("prop") == "pageprops"
                      else refused(WIKIDATA))
    ok(official_site("Trine Thunder", page) is None, "Wikidata refused by its robots.txt: no official website, no crash")
    w = from_wikipedia({"name": "Shanley"}, ask)
    ok(w and w["title"] == "Shanley High School" and w["logo"] == "thumb", "Wikipedia: the article whose title names it, its logo file")

    red = Image.new("RGBA", (400, 300), (0, 0, 0, 0))
    for x in range(100, 300):
        for y in range(50, 250):
            red.putpixel((x, y), (194, 4, 48, 255) if x < 230 else (230, 180, 20, 255))
    ok(trimmed(red).size == (200, 200) and colors(trimmed(red))[0].startswith("#C"), "trimmed to its edges, red first")
    import clean_logo
    boxed = clean_logo.badge(side=600)
    white = Image.new("RGB", (300, 300), "white")
    white.paste((0, 0, 128), (100, 120, 200, 180))
    ok(trimmed(white).size == (100, 60), "a logo on white is trimmed to its ink")

    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "morning"
        teams = ["becker-big-lake", "nwc", "shanley", "elk", "lp"]
        db = FakeDb(answers={"club_events?": [{"team_ids": [t, "a"], "sport": "Boys Hockey"} for t in teams],
                             # the PATCH answers the row it changed: "lp" got a logo another way since prepare
                             "teams?id=eq.": lambda m, path, body: [] if "eq.lp" in path else [{"id": "x"}],
                             "teams?": [{"id": "becker-big-lake", "name": "Becker-Big Lake"}, {"id": "nwc", "name": "North Wright County"},
                                        {"id": "shanley", "name": "Shanley"},
                                        {"id": "elk", "name": "Elk River-Zimmerman", "logo_refused": [p["logo"]]},
                                        {"id": "lp", "name": "Long Prairie"}]})
        db.url = "https://db.example"
        (folder).mkdir()
        (folder / "logos-2.jsonl").write_text('{"team": "t1", "answer": "yes"}\n')  # an earlier prepare's
        db.storage_put = lambda path, data, kind: db.calls.append(("PUT", path, kind, data))
        pages = {"Becker-Big Lake": dict(p, page="https://www.mshsl.org/schools/becker-high-school"), "Shanley": None,
                 "North Wright County": None, "Elk River-Zimmerman": dict(p, page="e"),
                 "Long Prairie": dict(p, page="l", logo="https://x/lp.png")}
        found = prepare(folder / "logos", db, date(2026, 11, 10), league=lambda t: pages[t["name"]],
                        wikipedia=lambda t: w if t["name"] == "Shanley" else None,
                        bound=lambda p: {"logo": "https://cdn/lp.png", "page": "https://bound/lp"} if p["page"] == "l" else None,
                        grab=lambda url, dest: (boxed if url == p["logo"] else red).save(dest))
        batch = (folder / "logos" / "batch.txt").read_text().splitlines()
        ok(not (folder / "logos-2.jsonl").exists(), "an earlier prepare's answers go: their keys were other teams'")
        ok(len(found) == 3 and (folder / "logos" / "sheet.png").exists() and len(batch) == 5
           and next(json.loads(b) for b in batch[2:] if "Becker" in b)["co_op"].startswith("Becker-Big Lake plays as one team"),
           "the found logos go on one sheet, a co-op's line saying whose logo it is")
        key = {t["name"]: t["key"] for t in found}
        (folder / "logos.jsonl").write_text(f'{{"team": "{key["Becker-Big Lake"]}", "answer": "yes", "why": "a bulldog in blue"}}\n'
                                            f'prose\n{{"team": "{key["Shanley"]}", "answer": "yes", "why": "an S"}}\n')
        (folder / "logos-2.jsonl").write_text(f'{{"team": "{key["Becker-Big Lake"]}", "answer": "yes", "why": "a bulldog"}}\n'
                                              f'{{"team": "{key["Shanley"]}", "answer": "unsure", "why": "no name on it"}}\n')
        for f in ("logos.jsonl", "logos-2.jsonl"):
            with open(folder / f, "a") as out:
                out.write(f'{{"team": "{key["Long Prairie"]}", "answer": "yes"}}\n{{"team": ["t9"], "answer": "yes"}}\n')
        r = Run(folder, date(2026, 11, 10), db)
        lines = keep(r)
        puts = [c for c in db.calls if c[0] == "PUT" and c[1].startswith("places/")]
        patch = [c for c in db.calls if c[0] == "PATCH"]
        patch = [c for c in patch if "becker" in c[1]]
        own = [c for c in db.calls if c[0] == "PUT" and c[1].startswith("place-sources/") and "becker" in c[1]]
        stem = Path(puts[0][1]).stem
        ok([c[1] for c in own] == [f"place-sources/teams/becker-big-lake/{stem}-theirs.png", f"place-sources/teams/becker-big-lake/{stem}.json"]
           and own[0][3] == (folder / "logos" / "becker-big-lake.png").read_bytes() and own[0][3] != puts[0][3],
           f"its own flat file is kept beside the lit one: {[c[1] for c in own]}")
        ok(len(puts) == 2 and puts[0][1].startswith("places/teams/becker-big-lake/logo-") and len(patch) == 1
           and patch[0][1] == "teams?id=eq.becker-big-lake&logo_url=is.null&select=id"
           and patch[0][2]["logo_url"] == "https://db.example/storage/v1/object/public/" + puts[0][1]
           and patch[0][2]["colors"][0] == patch[0][2]["color"], "two yeses: the logo is saved once and the team takes it")
        sent = [x for c in db.calls if c[1] == "rpc/record_two_check_splits" for x in c[2]["p_rows"]]
        ok(sent and {x["agent"] for x in sent} == {"team logos"} and key["Long Prairie"] in {x["item"] for x in sent},
           f"each team's two checks settled by Two-checks' both, the rows kept: {sent}")
        lines = order(lines)
        put = Image.open(io.BytesIO(puts[0][3]))
        fill = put.getpixel((put.width // 4, put.height // 2))  # the badge's own white fill, left of its mark
        ok(put.size == (512, 512) and put.getpixel((0, 0))[3] == 0 and fill[3] == 255 and min(fill[:3]) > 230
           and "both readings said yes; cut off its white box, lit. Wrong?" in order(lines)[0],
           "a logo on a white box goes live cut off it, its own white kept, and the report says what was done")
        ok(lines[0].startswith("- Logo live: Becker-Big Lake, Becker High School's, as its first school")
           and f"logo_refused = array_append(logo_refused, '{p['logo']}') where id = 'becker-big-lake';" in lines[0],
           "the report says whose logo it is and how to take it down for good")
        ok(next(t for t in found if t["name"] == "Long Prairie")["source"] == "Bound"
           and next(t for t in found if t["name"] == "Becker-Big Lake")["source"] == "the state league",
           "Bound's logo when it has the school, the league's when not")
        ok("- Logo already there: Long Prairie has one now, so the one found was left out" in lines,
           "a team that got a logo another way since prepare keeps it, and the report doesn't call the found one live")
        ok("- Still waiting on a logo: Elk River-Zimmerman: Becker High School's page shows the logo taken down before" in lines,
           "a logo taken down is never put back")
        ok(lines[1] == "- Still waiting on a logo: Shanley: Shanley High School from Wikipedia, the check said unsure: no name on it",
           "anything but two yeses waits, and says why")
        ok("- Still waiting on a logo: North Wright County: no school page names it (league, Wikipedia or its game on Bound)" in lines,
           "a team not found says so")
        n = len(db.calls)
        ok(order(keep(r)) == lines and len(db.calls) == n, "a finish run again neither writes nor reports twice")
        ok(keep(Run(Path(tmp) / "none", date(2026, 11, 10), db)) == [] and len(db.calls) == n,
           "a morning with no new team: no lines, nothing written")
        broken = Run(Path(tmp) / "broken", date(2026, 11, 10), db)
        (broken.folder / "logos").mkdir(parents=True)
        (broken.folder / "logos" / "found.json").write_text('{"teams": [{"key"')
        ok(keep(broken)[0].startswith("[morning] team logos failed:"), "a step that breaks is a line, never a lost report")
    yes, unsure = {"answer": "yes"}, {"answer": "unsure", "why": "no name on it"}
    ok(doubt([yes, {"answer": "Yes."}]) is None and doubt([yes, unsure]) is unsure and doubt([{}, yes]) == {},
       "Two-checks' both rule: two yeses (a 'Yes.' too) and no doubt; else the reading that doubts, a missing one too")
    loose = [{"answer": w} for w in ("Yes, but the colours are off", "agree", "true", "YES!")]
    ok([doubt([yes, a]) for a in loose] == loose[:3] + [None],
       "only a plain yes counts, punctuation and case aside: 'Yes, but…', 'agree' and 'true' are no yes (the old rule)")
    ok(names("St. Cloud State University", "St. Cloud State"), "a college's article names it")
    ok(names("University of Wisconsin–Whitewater", "UW-Whitewater") and names("University of Wisconsin–La Crosse", "UW-La Crosse")
       and names("University of Wisconsin–Oshkosh", "UW–Oshkosh"), "UW is the University of Wisconsin (game-card 47)")
    ok(not names("University of Wisconsin–Oshkosh", "UW-Whitewater") and not names("Universities of Wisconsin", "UW-Whitewater")
       and not names("University of Wisconsin–Whitewater", "Whitewater"), "another campus, or the system, is not that UW")
    ok(not names("La Crosse, Wisconsin", "UW-La Crosse") and not names("Whitewater, Wisconsin", "UW-Whitewater"),
       "a UW campus is not its town")

    # A college opponent's logo is its athletics article's: the university's own article shows a seal or a wordmark
    # (UW-Stevens Point's seal, Trine's and Transylvania's text), and "Wooster school" finds Wooster School, not the
    # College of Wooster (learning-loops 26, 2026-12-12).
    def college_ask(params):
        if params.get("list") == "search":
            return {"query": {"search": [{"title": t} for t in {
                "UW-Stevens Point athletics": ["University of Wisconsin–Stevens Point", "Wisconsin–Stevens Point Pointers"],
                "Wooster athletics": ["Wooster School", "Wooster, Ohio", "Wooster Fighting Scots"],
                "Trine athletics": ["Trine University"]}[params["srsearch"]]]}}
        if params["action"] == "parse":
            return {"parse": {"images": [f"{params['page']} logo.svg"]}}
        return {"query": {"pages": {"1": {"imageinfo": [{"url": "u"}]}}}}
    ok((from_wikipedia({"name": "UW-Stevens Point", "college": True}, college_ask) or {}).get("title")
       == "Wisconsin–Stevens Point Pointers"
       and (from_wikipedia({"name": "Wooster", "college": True}, college_ask) or {}).get("title") == "Wooster Fighting Scots",
       "a college team: its athletics article, not the university's, another school's or its town's")
    # Every SIDEARM athletics site shows its team logo at /images/logos/site/site.png, under a robots.txt that refuses
    # /images/; its home page names the same file on SIDEARM's CDN in og:image (Jesse, 2026-12-12: "one easy search
    # found it https://trinethunder.com/sports/mens-basketball"). The site is the athletics article's official website.
    def site_ask(params):
        if params.get("list") == "search":
            return {"query": {"search": [{"title": "Trine University"}, {"title": "Trine Thunder"}]}}
        if params.get("prop") == "pageprops":
            return {"query": {"pages": {"7": {"title": "Trine Thunder", "pageprops": {"wikibase_item": "Q7842147"}}}}}
        if params.get("action") == "wbgetclaims":
            assert params["_api"] == "wikidata" and params["entity"] == "Q7842147" and params["property"] == "P856"
            return {"claims": {"P856": [{"mainsnak": {"datavalue": {"value": "https://trinethunder.com/"}}}]}}
        raise AssertionError(f"Wikipedia's logo file asked for: {params}")
    cdn = "https://dbukjj6eu5tsf.cloudfront.net/sidearm.sites/trine.sidearmsports.com/images/logos/site/site.png"
    home = (f'<meta property="og:image" content="https://images.sidearmdev.com/convert?url={urllib.parse.quote(cdn, safe="")}'
            '&amp;type=jpeg&amp;width=1200">')
    read = []
    got = from_wikipedia({"name": "Trine", "college": True}, site_ask, get=lambda u: read.append(u) or (200, home))
    ok(got and got["logo"] == cdn and got["page"] == "https://trinethunder.com/" and got["source"] == "its athletics site"
       and got["title"] == "Trine Thunder" and read == ["https://trinethunder.com/"],
       f"a college team: its athletics site's logo first, from SIDEARM's CDN as its home page names it: {got}")
    plain = from_wikipedia({"name": "Trine", "college": True},
                           lambda p: college_ask(p) if p.get("action") == "parse" or "titles" in p and "File:" in p["titles"]
                           else site_ask(p), get=lambda u: (200, '<meta property="og:image" content="https://x/hero.jpg">'))
    ok(plain and plain["source"] == "Wikipedia" and plain["title"] == "Trine Thunder",
       f"a site that isn't SIDEARM's: the athletics article's logo: {plain}")
    # Wikipedia's search often misses the athletics article ("Transylvania athletics" finds only the university):
    # the university's infobox names it, linked or as the nickname alone (Trine's "Thunder").
    def infobox_ask(params):
        if params.get("list") == "search":
            return {"query": {"search": [{"title": "Transylvania University"}, {"title": "Andy Samberg"}]}}
        if params.get("prop") == "wikitext":
            assert params["page"] == "Transylvania University", params
            return {"parse": {"wikitext": {"*": "{{Infobox university\n | sports_nickname       = [[Transylvania Pioneers|Pioneers]]\n"
                                                 "| mascot = Raf, [[Rafinesque's big-eared bat]]\n}}"}}}
        return college_ask(params)
    ok((from_wikipedia({"name": "Transylvania", "college": True}, infobox_ask) or {}).get("title") == "Transylvania Pioneers",
       "the athletics article the university's infobox links as its nickname")
    trine = lambda p: ({"parse": {"wikitext": {"*": "| nickname = Thunder\n| mascot = Storm, a white tiger\n"}}}
                       if p.get("prop") == "wikitext" else college_ask(p))
    ok((from_wikipedia({"name": "Trine", "college": True}, trine) or {}).get("title") == "Trine Thunder",
       "a nickname with no link: the school and its nickname, as athletics articles are named")
    # "UW-Platteville athletics" finds a branch campus first, whose place words read as a nickname (BP app backlog 172).
    def branch_ask(params):
        if params.get("list") == "search":
            return {"query": {"search": [{"title": "University of Wisconsin–Platteville Baraboo Sauk County"},
                                         {"title": "University of Wisconsin–Platteville"}]}}
        if params.get("prop") == "wikitext":
            assert params["page"] == "University of Wisconsin–Platteville", params
            return {"parse": {"wikitext": {"*": "| sports_nickname = [[Wisconsin–Platteville Pioneers|Pioneers]]\n"
                                                 "| colors = Orange and blue<ref>{{Cite web |title=x}}</ref>\n"}}}
        return college_ask(params)
    got = from_wikipedia({"name": "UW-Platteville", "college": True}, branch_ask)
    ok((got or {}).get("title") == "Wisconsin–Platteville Pioneers",
       f"a branch campus is not the athletics article: on to the university's infobox: {got and got['title']}")
    ok((got["nickname"], got["colors"]) == ("Pioneers", "Orange and blue"),
       f"the helper is told a college's nickname and colors: {got['nickname']}, {got['colors']}")
    ok([nickname_in(t, n) for t, n in (("Wisconsin–Stevens Point Pointers", "UW-Stevens Point"), ("Wooster Fighting Scots", "Wooster"),
                                       ("UW-Platteville Pioneers", "UW-Platteville"))] == ["Pointers", "Fighting Scots", "Pioneers"],
       "an athletics article's title gives the nickname")
    ok(from_wikipedia({"name": "Trine", "college": True},
                      lambda p: {"parse": {}} if p.get("prop") == "wikitext" else college_ask(p)) is None,
       "a college with no athletics article: nothing, never the university's seal")
    db = FakeDb(answers={"club_events?": [{"team_ids": ["saint-johns", "wooster"], "sport": "Basketball",
                                           "source_name": "SJU Athletics"},
                                          {"team_ids": ["becker", "sartell"], "sport": "Boys Hockey",
                                           "source_name": "Sartell High School"}],
                         "teams?": [{"id": "wooster", "name": "Wooster"}, {"id": "becker", "name": "Becker"}]})
    got = {t["id"]: t["college"] for t in todo(db, date(2026, 12, 12))[0]}
    ok(got == {"wooster": True, "becker": False} and all("source_name" in p for _, p, _ in db.calls
                                                          if p.startswith("club_events?")),
       f"a team waiting on an SJU or CSB game is a college: {got}")
    only = todo(db, date(2026, 12, 12), only=["becker"])[0]
    ok([t["id"] for t in only] == ["becker"], "the night looks up only the teams its Misses name")

    # Trine (learning-loops 29, 2026-12-12): Wikidata names trine.edu, so its athletics site comes from SIDEARM's games
    # list, as it stood that day: a home game on its own site names trinethunder.com, an away one trine.edu/athletics,
    # and SJU's game at UW-Stevens Point's invite names UWSP's page as Trine's.
    def entry(school, home, away, home_site, away_site, away_id=1141):
        return {"school_id": school, "home_team": {"school_global_id": school, "name": home, "website": home_site},
                "away_team": {"school_global_id": away_id, "name": away, "website": away_site}}
    listed = [entry(1141, "University of Wisconsin-Stevens Point", "Trine", "http://athletics.uwsp.edu/",
                    "https://athletics.uwsp.edu/sports/2026/12/2/2026-pointer-mbb-invite.aspx", 1091),
              entry(1036, "Marian University", "Trine", "https://muknights.com", "http://www.trine.edu/athletics/", 1091),
              entry(1091, "Trine University", "Alfred State College", "https://trinethunder.com/", "http://alfred.edu", 900),
              entry(62, "St. John's University", "Alabama", "http://www.redstormsports.com/", "http://rolltide.com", 8),
              entry(1115, "Saint John's University", "Trine", "http://www.gojohnnies.com/", "https://athletics.uwsp.edu/", 1091)]
    uwsp = cdn.replace("trine.sidearmsports.com", "uwsp.sidearmsports.com")
    sites = {"https://trinethunder.com/": "<title>Trine University Athletics - Official Athletics Website</title>" + home,
             "https://athletics.uwsp.edu/": "<title>University of Wisconsin-Stevens Point Athletics</title>"
                                            + home.replace(urllib.parse.quote(cdn, safe=""), urllib.parse.quote(uwsp, safe=""))}
    read = []
    got = from_sidearm_list({"name": "Trine", "college": True}, listed, get=lambda u: read.append(u) or (200, sites[u]))
    ok(got and got["logo"] == cdn and got["page"] == "https://trinethunder.com/" and got["source"] == "its athletics site"
       and read == ["https://trinethunder.com/"],
       f"Trine: its own home game in SIDEARM's list names its athletics site, and its logo is the CDN's: {got} {read}")
    got = from_sidearm_list({"name": "Trine", "college": True}, listed[:2] + listed[4:],
                            get=lambda u: read.append(u) or (200, sites.get(u, "<title>Trine University</title>")))
    ok(got is None, f"only away games naming another school's site or a site not SIDEARM's: nothing, never UWSP's logo: {got}")
    ok(from_sidearm_list({"name": "Saint John's", "college": True}, listed, get=lambda u: 1 / 0) is None,
       "a name two schools in the list answer to (New York's St. John's, Minnesota's): nothing")

    def prepared(rows, teams, **sources):
        db = FakeDb(answers={"club_events?": rows, "teams?": teams})
        with tempfile.TemporaryDirectory() as tmp:
            prepare(Path(tmp) / "logos", db, date(2026, 12, 12), grab=lambda url, dest: red.save(dest),
                    **{"league": lambda t: None, "wikipedia": lambda t: None, "game": lambda t: None, **sources})
            return json.loads((Path(tmp) / "logos" / "found.json").read_text())
    sju = [{"team_ids": ["saint-johns", "trine"], "sport": "Basketball", "source_name": "SJU Athletics"}]
    asked = []
    got = prepared(sju, [{"id": "trine", "name": "Trine"}],
                   college=lambda t: asked.append(t["name"]) or from_sidearm_list(t, listed, get=lambda u: (200, sites[u])),
                   wikipedia=lambda t: 1 / 0)
    ok([(t["logo_url"], t["source"]) for t in got["teams"]] == [(cdn, "its athletics site")] and asked == ["Trine"],
       f"a college team waiting on an SJU game: SIDEARM's list first, Wikipedia not asked: {got}")

    # North Lakes (learning-loops 29): the league's page has no logo and Bound has no page, but the league's page links
    # the school's own site, and its home page shows "Huskies Logo2 (OFFICIAL).png" beside its "fullcolor logo.png"
    # (the academy's own mark, not the team's), as read 2026-12-12.
    nla_league = ('<h1><div>North Lakes Academy</div></h1><p>Nickname: Huskies</p><p>308 15th Street SW</p><p>Forest Lake,</p>'
                  '<p>MN</p><div class="school-intro__social"><a href="http://www.northlakesacademy.org" class="school-intro__link">'
                  'Visit  <span class="visually-hidden">North Lakes Academy</span> Website</a>'
                  '<a href="https://gobound.com/mn/schools/northlakesacademy/calendar">Bound</a></div>')
    wix = "https://static.wixstatic.com/media/bbfcca_393fe717bef1475fb827b831eaa41637~mv2.png/v1/crop/x_50,y_58,w_359,h_414/fill/"
    nla_home = ('<img fetchpriority="high" sizes="297px" srcSet="https://static.wixstatic.com/media/bbfcca_7f5~mv2.png/v1/crop/'
                'x_0,y_102,w_3906,h_1800/fill/w_297,h_135,al_c,q_85/fullcolor%20logo.png 1x" src="/x.png">'
                f'<img loading="lazy" sizes="275px" srcSet="{wix}w_275,h_318,al_c,q_85/Huskies%20Logo2%20(OFFICIAL).png 1x, '
                f'{wix}w_501,h_580,al_c,lg_1,q_85/Huskies%20Logo2%20(OFFICIAL).png 2x" alt="">')
    nla = league_page(nla_league)
    ok(nla["site"] == "http://www.northlakesacademy.org" and nla["logo"] is None and nla["nickname"] == "Huskies",
       f"a league page names the school's own site: {nla}")
    read = []
    got = from_school_site(nla, get=lambda u: read.append(u) or (200, nla_home))
    ok(got == {"logo": f"{wix}w_501,h_580,al_c,lg_1,q_85/Huskies%20Logo2%20(OFFICIAL).png", "page": "http://www.northlakesacademy.org",
               "source": "its school's site"} and read == ["http://www.northlakesacademy.org"],
       f"its school's site: the largest copy of the image named a logo and the nickname, not the school's own mark: {got}")
    ok(from_school_site({**nla, "nickname": "Bears"}, get=lambda u: (200, nla_home)) is None
       and from_school_site({**nla, "site": ""}, get=lambda u: 1 / 0) is None,
       "no image named a logo and the nickname or school, or no site: nothing")
    got = prepared([{"team_ids": ["north-lakes", "sauk"], "sport": "Boys Hockey"}], [{"id": "north-lakes", "name": "North Lakes"}],
                   league=lambda t: {**nla, "page": "https://www.mshsl.org/schools/north-lakes-academy", "source": "the state league",
                                     "coop": None},
                   bound=lambda p: None, school=lambda p: from_school_site(p, get=lambda u: (200, nla_home)))
    ok([(t["logo_of"], t["source"], t["page"]) for t in got["teams"]]
       == [("North Lakes Academy", "its school's site", "http://www.northlakesacademy.org")],
       f"North Lakes: the league's page has no logo, Bound none, so its school's own site's: {got}")

    hca = {"site": "http://www.heritageweb.org", "nickname": "Eagles", "title": "Heritage Christian Academy"}
    icons = lambda *px: "".join(f'<link rel="apple-touch-icon" sizes="{n}x{n}" href="/apple-icon-{n}x{n}.png" />' for n in px)
    seen = lambda page: (from_school_site(hca, get=lambda u: (200, page)) or {}).get("logo")
    ok(seen(icons(57, 144, 114)) == "http://www.heritageweb.org/apple-icon-144x144.png",
       "a school's site with no logo in its header: its largest home-screen icon")
    ok([seen(x) for x in ("", icons(57, 114), '<link rel="apple-touch-icon" href="/a.png">', '<link rel="icon" sizes="192x192" href="/f.png">')]
       == [None] * 4, "no icon, a small one, one that says no size, or a favicon: nothing")
    top = '<img src="https://heritageweb.org/home-header-logo-v3.png"><img src="/acsi-affiliate-logo.png">' + icons(144)
    ok(seen(top) == "https://heritageweb.org/home-header-logo-v3.png", "its header's logo comes before a partner's and the icon")
    ok(seen('<img src="https://partner.org/logo.png">' + icons(144)) == "http://www.heritageweb.org/apple-icon-144x144.png",
       "a logo another site holds is not the school's")
    header = Image.new("RGBA", (415, 128), (0, 0, 0, 0))
    ImageDraw.Draw(header).ellipse([0, 0, 179, 127], fill=(30, 40, 120, 255))
    oval = header.crop((0, 0, 180, 128))
    ImageDraw.Draw(header).rectangle([190, 40, 414, 90], fill=(255, 255, 255, 255))
    ok(mark_of(header) and mark_of(header).size == oval.size, f"a header's oval without the name beside it: {mark_of(header)}")
    ok(mark_of(Image.new("RGBA", (415, 128), (30, 40, 120, 255))) is None and mark_of(header.resize((207, 64))) is None,
       "a header with no gap, or a mark under 100 px, is not taken")

    words_only = {"title": "Heritage Christian Academy", "logo": None, "nickname": "Eagles", "colors": "", "town": "", "coop": None,
                  "site": hca["site"], "page": "https://www.mshsl.org/schools/heritage-christian-academy", "source": "the state league"}
    for icon, logos, why in (("https://h.test/icon.png", ["https://h.test/icon.png"], []),
                             (None, [], ["Heritage Christian Academy's site shows only its name in words"])):
        with tempfile.TemporaryDirectory() as tmp:
            db = FakeDb(answers={"club_events?": [{"team_ids": ["hca", "sauk"], "sport": "Boys Basketball"}],
                                 "teams?": [{"id": "hca", "name": "Heritage Christian"}]})
            prepare(Path(tmp) / "logos", db, date(2026, 12, 29), league=lambda t: dict(words_only), bound=lambda p: None,
                    school=lambda p: {"logo": "https://h.test/logo.png", "page": hca["site"], "source": "its school's site",
                                      "header": True, "icon": icon},
                    grab=lambda url, dest: (Image.new("RGBA", (415, 128), (30, 40, 120, 255)) if "logo" in url else red).save(dest))
            got = json.loads((Path(tmp) / "logos" / "found.json").read_text())
        ok([t["logo_url"] for t in got["teams"]] == logos and [t["why"] for t in got["missed"]] == why,
           f"a header that is only words: the home-screen icon, else the team waits: {got}")

    def bare_ask(params):  # an article with no image named like a logo, its Wikidata item naming the school's site
        if params.get("list") == "search":
            return {"query": {"search": [{"title": "North Lakes Academy"}]}}
        if params.get("prop") == "pageprops":
            return {"query": {"pages": {"3": {"pageprops": {"wikibase_item": "Q1"}}}}}
        if params.get("action") == "wbgetclaims":
            return {"claims": {"P856": [{"mainsnak": {"datavalue": {"value": "https://www.northlakesacademy.org/"}}}]}}
        return {"parse": {"images": ["NLA building.jpg"]}}
    got = from_wikipedia({"name": "North Lakes Academy"}, bare_ask)
    ok(got and got["logo"] is None and got["site"] == "https://www.northlakesacademy.org/" and got["title"] == "North Lakes Academy",
       f"a school article with no logo names its own site, from Wikidata, for the last source: {got}")

    # A logo the logo check called wrong (logo-cutouts 11): its team is looked up though it has one, and swapped only
    # while it still shows that one.
    db = FakeDb(answers={"logo_looks?select=shows": [{"shows": "team:dodge", "url": "u/comet", "tried_on": None}],
                         "teams?select=id,name,logo_url,logo_refused": [
                             {"id": "dodge", "name": "Dodge County", "logo_url": "u/comet", "logo_refused": []}]})
    got, later = todo(db, date(2026, 12, 28))
    ok([(t["id"], t["replaces"]) for t in got] == [("dodge", "u/comet")] and later == 0, f"a wrong logo's team is looked up: {got}")
    with tempfile.TemporaryDirectory() as tmp:
        r = Run(Path(tmp) / "morning", date(2026, 12, 28), FakeDb(answers={"teams?id=eq.dodge&logo_url=eq.u%2Fcomet": [{"id": "dodge"}]}))
        r.db.url, r.db.storage_put = "https://db.test", lambda path, data, kind: None
        (r.folder / "logos").mkdir(parents=True)
        pic = Path(tmp) / "t1.png"
        im = Image.new("RGBA", (400, 400), (0, 0, 0, 0))
        ImageDraw.Draw(im).ellipse([10, 10, 390, 390], fill=(2, 22, 136, 255))
        im.save(pic)
        (r.folder / "logos" / "found.json").write_text(json.dumps({"today": "2026-12-28", "later": 0, "missed": [], "teams": [
            {**got[0], "key": "t1", "file": str(pic), "logo_of": "Dodge County", "coop": False, "source": "its page",
             "page": "https://d.test", "logo_url": "https://d.test/cat.png", "hex": ["#021688"]}]}))
        for n in READINGS:
            (r.folder / n).write_text('{"team": "t1", "answer": "yes"}\n')
        lines = keep(r)
        patches = [c for c in r.db.calls if c[0] == "PATCH"]
        ok(lines[0].startswith("- Logo live: Dodge County") and patches[0][1].startswith("teams?id=eq.dodge&logo_url=eq.u%2Fcomet")
           and patches[0][2]["color"] == "#021688" and patches[1][2] == {"tried_on": "2026-12-28"},
           f"its own logo and color replace the wrong one, and the try is remembered: {lines} {patches}")
        (r.folder / "logos" / "kept.json").unlink()
        (r.folder / "logos" / "found.json").write_text(json.dumps({"today": "2026-12-28", "later": 0, "teams": [], "missed": [
            {**got[0], "why": "its page shows the logo it has now", "confirmed": True}]}))
        r.db.calls.clear()
        lines = keep(r)
        ok(lines == ["- Logo right after all: Dodge County: its page shows the logo it has now"]
           and [c[2]["settled"] for c in r.db.calls if c[0] == "PATCH"] == [True],
           f"its school's page showing the same logo settles it as right: {lines}")

    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep"])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--teams", help="prepare only these team ids, comma-separated (the night's logo Misses)")
    ap.add_argument("--runs", default="morning", help="the run folder under .runs: the Town data loop's night uses "
                                                       "night, so the morning's logos stay its own")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    from registry import find_root
    from morning_run import Run
    from read_events import LOCAL
    r = Run(find_root() / ".runs" / a.runs, datetime.now(LOCAL).date(), run.Supabase())
    if a.step == "prepare":
        prepare(r.folder / "logos", r.db, r.today, only=a.teams.split(",") if a.teams else None)
    elif a.step == "keep":
        print("\n".join(keep(r, a.dry_run)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
