#!/usr/bin/env python3
"""Place photos: is each live place photo still on the page it came from, and what could replace a
stale one. The monthly photo refresh (sources/models/photos.md) runs it in the cloud; BP app's
place-photos skill imports its picture-finding, an Event's picture subjects and the one way to save a
picture (save_picture) from here, so there is one copy.

    python3 sources/scripts/place_photos.py check [--logos | --scenes]   every live photo (or logo, or scene) against
                                                                  its page: .runs/photos/check-<kind>.json, stale ones printed
    python3 sources/scripts/place_photos.py candidates           the pages of each stale photo and of every place
                                                                  still without a real photo, their pictures drawn
                                                                  on .runs/photos/sheet-<n>.png
    python3 sources/scripts/place_photos.py live-sheets          every live photo drawn, numbered by row id, on
                                                                  .runs/photos/live-<n>.png, for the monthly look
    python3 sources/scripts/place_photos.py propose <key> <n>    candidate n saved as a proposal: <key> is a stale
                                                                  row's id (it takes that slot) or an entry id (a
                                                                  first photo); the app shows none until Jesse's yes
    python3 sources/scripts/place_photos.py takedown <row id> "<reason>"   a live photo that isn't a real one, saved
                                                                  as a take-down pick; it stays up until Jesse's yes
    python3 sources/scripts/place_photos.py retire <row id> "<why>"     that picture down now, by hand (retire): the
                                                                  undo of a morning's pick its report line names
    python3 sources/scripts/place_photos.py sql                  the database's private.event_subject and
                                                                  private.season_of, from SUBJECTS and SEASONS: a
                                                                  change to either goes in a new migration
    python3 sources/scripts/place_photos.py --selftest

Any of them takes --town T (a sources/towns/ file's name): a proposal goes in that town's photo folder.

`check` reads and `propose`, `takedown` and `retire` write with SUPABASE_URL and a key (db.py: the morning job's
keys); pages and pictures are read with run.py's polite fetch (robots.txt, crawl-delay, one request
per server). A photo is matched by its fingerprint (a difference hash), so the check works however the
photo was added. Jesse's own walk photos have no page, and a Facebook or Instagram page is read only
through Apify (ADR-020): both are skipped. A scene is checked the same way, except that age never makes
one stale and a Forum paper's story counts as ok when its page answers (too_slow_to_read).
"""
import concurrent.futures as cf
import hashlib
import html as htmllib
import io
import json
import random
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from collections import Counter
from datetime import date
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402  (the polite fetch)
from db import Db, DbError  # noqa: E402
from towns import TOWNS, DEFAULT, lookup  # noqa: E402

TOWN = TOWNS[DEFAULT]['photo_slug']  # the photo store's folder and place_photos.town; --town sets it
OUT = Path(__file__).resolve().parents[2] / '.runs' / 'photos'
LONG_SIDE = 2000  # a 3:2 photo fills the Event page's 402 x 410 pt top at 3x from 1845 px (event-photo-sharp, 2026-11-17)
MIN_PHOTO = 200  # short side
STALE_DAYS = 365
WALK_CREDIT = 'Block Party'
SOCIAL = re.compile(r'(^|\.)(facebook|instagram)\.com$')

EXT = r'\.(?:jpe?g|png|webp)(?:\?[^"\'\s)]*)?'
ATTR = re.compile(r'(?:src|data-src|data-lazy-src|data-bg|data-image|data-original|href|content)\s*=\s*["\']([^"\']+?'
                  + EXT + r')["\']', re.I)
SRCSET = re.compile(r'srcset\s*=\s*["\']([^"\']+)["\']', re.I)
IMG_ATTR = re.compile(r'\b(?:src|data-[\w-]*(?:src|load|image|original))\s*=\s*["\']([^"\']+)["\']', re.I)
ALT = re.compile(r'\balt\s*=\s*["\']([^"\']*)["\']', re.I)
BG = re.compile(r'url\(\s*["\']?([^"\')]+?' + EXT + r')["\']?\s*\)', re.I)
SHARE_KEYS = ('og:image', 'og:image:url', 'og:image:secure_url', 'twitter:image', 'twitter:image:src')
NOT_PHOTO = re.compile(r'logo|icon|favicon|sprite|badge|placeholder|blank|spacer|avatar|emoji|gravatar|arrow|button|'
                       r'loader|pixel|1x1|facebook|instagram|twitter|youtube|linkedin|pinterest|google(?!usercontent)|yelp|tripadvisor|'
                       r'bbb|visa|mastercard|paypal|apple-pay|seal|award|cookie', re.I)
# Google Sites serve every photo from lh*.googleusercontent.com with no extension, and the link dies within
# minutes (St. Joseph Farmers' Market, 2026-10-19). That host's robots.txt doesn't answer, so the polite
# fetch waits 10 s between its pictures: they go first, before the page's other pictures.
EXPIRING = re.compile(r'googleusercontent\.com/', re.I)
# File names (or alt text) that usually mean the place itself, tried before the rest of the page
PLACE_WORDS = re.compile(r'interior|exterior|inside|outside|store|shop|front|building|location|dining|patio|room|'
                         r'team|staff|about|space|venue|crew|owner|family|lobby|office|bar|kitchen|cafe|restaurant|park',
                         re.I)
SOCIAL_ICON = r'facebook|instagram|twitter|x-logo|tiktok|youtube|linkedin|yelp|pinterest|tripadvisor|google|apple-pay|visa|mastercard'
COMMONS = 'https://commons.wikimedia.org/w/api.php'


# --- Reading a page's pictures -----------------------------------------------------------------------

def metas(page):
    for tag in re.findall(r'<meta\b[^>]*>', page, re.I):
        key = re.search(r'(?:property|name)\s*=\s*["\']([^"\']+)', tag, re.I)
        val = re.search(r'content\s*=\s*["\']([^"\']+)', tag, re.I)
        if key and val:
            yield key.group(1).strip().lower(), htmllib.unescape(val.group(1).strip())


def full_size(u):
    """The original upload behind a resized copy a site builder serves: WordPress's -300x120,
    Shopify's _400x, Wix's /v1/fill/... transform, Squarespace's format=750w; Yext's (chains' location
    pages) width=500,height=500 asked at the biggest we keep (Caribou's came at 500 px of 1600)."""
    u = re.sub(r'(/wp-content/uploads/.+)-\d+x\d+(\.\w+)(\?|$)', r'\1\2\3', u)
    if 'shopify' in u or '/cdn/shop/' in u:
        u = re.sub(r'_(\d+x\d*|x\d+)(@\dx)?(\.\w+)(\?|$)', r'\3\4', u)
    u = re.sub(r'(static\.wixstatic\.com/media/[^/]+)/v1/.*', r'\1', u)
    u = re.sub(r'(dynl?\.mktgcdn\.com/p/[^/]+)/width=\d+,height=\d+$', rf'\1/width={LONG_SIDE},height={LONG_SIDE}', u)
    return re.sub(r'format=\d+w', 'format=2500w', u)


def from_page(page, base):
    """Every picture a page names, with its alt text: its share picture, img and srcset (the
    biggest), backgrounds, and an <img>'s lazy or extension-less source (CivicPlus city sites serve
    /ImageRepository/Document?documentID=1638, and put a slideshow's photos in data-delay-load)."""
    found = [(v, '') for k, v in metas(page) if k in SHARE_KEYS]
    for m in re.finditer(r'<[^>]+>|url\([^)]*\)', page):
        tag = m.group(0)
        alt = (ALT.findall(tag) or [''])[0]
        sets = SRCSET.findall(tag)
        if sets:  # the last entry of a srcset is its biggest; a link may hold commas (Yext's width=500,height=500)
            found.append((re.findall(r'(?:^|,)\s*(\S+?)(?=,*(?:\s|$))', sets[0])[-1], alt))
        urls = ATTR.findall(tag) + BG.findall(tag)
        if tag[:4].lower() == '<img':
            urls += IMG_ATTR.findall(tag)
        found += [(u, alt) for u in urls]
    # a browser reads Documents\41\IMG.JPG as Documents/41/IMG.JPG (stjosephmn.gov's park photos)
    # a picture link has a / or a dot: src="false" is a site's unset value, not a file (Cole Papers' 404s)
    return [(urllib.parse.urljoin(base, u.replace('&amp;', '&').replace('\\', '/')), alt) for u, alt in found
            if not u.startswith('data:') and re.search(r'[/.]', u)]


def from_browser(item):
    """The same, from what Apify's browser saw on a page built in the browser."""
    return ([(item['og'], '')] if item.get('og') else []) + [(b['src'], '') for b in item.get('bgs') or []] + [
        (i['src'], i.get('alt') or '') for i in item.get('imgs') or []
        if not re.search(r'logo|brand', i.get('cls') or '', re.I)]


def photo_urls(found):
    """Of [(url, alt)], the pictures that may be photos, each once, at full size; place-named ones
    (by file name or alt text) first."""
    seen, out = set(), []
    for u, alt in found:
        u = full_size(u)
        # ?ver=2 on a .jpg is the same file; on /Document?documentID=1638 the query is the file
        key = re.sub(r'(\.(?:jpe?g|png|webp))\?.*', r'\1', u.split('#')[0], flags=re.I)
        if key not in seen and not NOT_PHOTO.search(u) and not NOT_PHOTO.search(alt):
            seen.add(key)
            out.append((u, alt))
    out.sort(key=lambda x: (not EXPIRING.search(x[0]),
                            not (PLACE_WORDS.search(x[0].rsplit('/', 1)[-1]) or PLACE_WORDS.search(x[1]))))
    return [u for u, _ in out]


def logo_urls(page, base):
    """Logo image URLs on a page, most likely first: 'logo' files, then icons, then the share picture."""
    found = []
    for m in re.finditer(r'<(?:img|link|meta|source)[^>]+>', page, re.I):
        tag = m.group(0)
        if not re.search(r'logo|og:image|apple-touch-icon|brand', tag, re.I) or re.search(SOCIAL_ICON, tag, re.I):
            continue  # a footer's Facebook or Yelp icon is "logo" too, and isn't theirs
        for u in re.findall(r'(?:src|href|content|data-src|srcset)="([^"\s]+)', tag):
            u = urllib.parse.urljoin(base, u.replace('&amp;', '&'))
            if re.search(r'\.(png|jpe?g|svg|webp)(\?|$)|format=', u, re.I):
                found.append((1 if 'og:image' in tag else 0, 0 if re.search(r'logo|brand', u, re.I) else 1, u))
    return list(dict.fromkeys(u for *_, u in sorted(found)))


def commons(query, n=4):
    """Freely licensed photos for a search on Wikimedia Commons: free to store with a credit."""
    params = {'action': 'query', 'format': 'json', 'generator': 'search', 'gsrsearch': f'filetype:bitmap {query}',
              'gsrnamespace': 6, 'gsrlimit': n, 'prop': 'imageinfo', 'iiprop': 'url|extmetadata', 'iiurlwidth': LONG_SIDE}
    req = urllib.request.Request(f'{COMMONS}?{urllib.parse.urlencode(params)}', headers={'User-Agent': run.UA})
    with urllib.request.urlopen(req, timeout=30) as r:
        pages = (json.loads(r.read()).get('query') or {}).get('pages', {}).values()
    out = []
    for p in sorted(pages, key=lambda p: p.get('index', 0)):
        ii = p['imageinfo'][0]
        meta = ii.get('extmetadata', {})
        out.append({'url': ii.get('thumburl') or ii['url'], 'page': ii['descriptionurl'], 'source': 'commons',
                    'licence': (meta.get('LicenseShortName') or {}).get('value'),
                    'author': re.sub(r'<[^>]+>', '', (meta.get('Artist') or {}).get('value', '')).strip()[:80]})
    return out


def credit(c):
    """A free photo names its author and licence; a website photo has none (the app shows its site)."""
    return f"{c.get('author') or 'Unknown'} · {c['licence']}" if c.get('licence') else None


def download(url, dest, svg_to_png=None):
    """One image to dest (.png, long side at most LONG_SIDE px) through the polite fetch's rules; its (w, h).
    An SVG needs `svg_to_png(svg, png, px)` (the skill passes Chrome's); without it, it is refused."""
    with run.polite_turn(url, refused='robots.txt disallows'):
        with run._open(urllib.request.Request(url, headers={'User-Agent': run.UA})) as r:
            data = r.read(15_000_000)
    if data.lstrip()[:5].lower() in (b'<?xml', b'<svg ') or url.lower().split('?')[0].endswith('.svg'):
        if not svg_to_png:
            raise RuntimeError('an SVG (no renderer here)')
        svg = dest.with_suffix('.svg')
        svg.write_bytes(data)
        svg_to_png(svg, dest, 1024)
        im = Image.open(dest)
    else:
        im = Image.open(io.BytesIO(data))
        im.load()
    im = ImageOps.exif_transpose(im).convert('RGBA')
    im.thumbnail((LONG_SIDE, LONG_SIDE))
    im.save(dest)
    return im.size


# --- Looking at pictures -----------------------------------------------------------------------------

def kind(im):
    """photo or graphic, by colour count and flat fill: a first sort, the sheet gets looked at."""
    im = im.convert('RGBA')
    if im.getchannel('A').getextrema()[0] < 250:
        return 'graphic'
    raw = im.convert('RGB').resize((64, 64)).tobytes()  # not getdata(): Pillow 12 deprecates it
    px = list(zip(raw[0::3], raw[1::3], raw[2::3]))
    buckets = {(r // 16, g // 16, b // 16) for r, g, b in px}
    top = Counter(px).most_common(1)[0][1] / len(px)
    return 'photo' if len(buckets) > 180 and top < 0.25 else 'graphic'


def dhash(im, n=8):
    """A picture's fingerprint that survives resizing and recompression (difference hash)."""
    g = list(im.convert('L').resize((n + 1, n)).tobytes())
    return sum(1 << i for i in range(n * n) if g[i // n * (n + 1) + i % n] > g[i // n * (n + 1) + i % n + 1])


def drawn(im):
    """A logo's drawn part: on white, the blank border (or a square's padding) trimmed. A saved logo
    is cut off its page and squared, so only this part matches the file on the page."""
    im = im.convert('RGBA')
    flat = Image.new('RGB', im.size, 'white')
    flat.paste(im, mask=im.getchannel('A'))
    box = ImageOps.invert(flat.convert('L')).point(lambda v: 255 if v > 24 else 0).getbbox()
    return flat.crop(box) if box else flat


def same_picture(a, b):
    return bin(a ^ b).count('1') <= 10


def verdict(row, page_hashes, today, complete=True):
    """ok; gone (its page answers 404 or 410); changed (every picture on the page was read and none is
    it); old (over a year, never a scene: a two-year-old hockey photo still shows hockey); or unsure (the
    page or some of its pictures didn't answer, so the photo may be among them: a slow city site timed
    out 16 times on 2026-10-18 and each looked "changed")."""
    if page_hashes is None:
        return 'gone' if complete else 'unsure'
    if not any(same_picture(row['hash'], h) for h in page_hashes):
        return 'changed' if complete else 'unsure'
    if row.get('kind') == 'scene':
        return 'ok'
    return 'old' if (today - date.fromisoformat(row['added_at'][:10])).days > STALE_DAYS else 'ok'


def webp(im, logo=False):
    """A photo at most LONG_SIDE px; a logo square (Search's logo view draws into a square), see-through."""
    if logo:
        im = im.convert('RGBA')
        side = max(im.size)
        sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
        sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
        im = sq
        im.thumbnail((1024, 1024), Image.LANCZOS)
    else:
        im = im.convert('RGB')
        im.thumbnail((LONG_SIDE, LONG_SIDE), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, 'WEBP', quality=90 if logo else 80, method=6)
    return buf.getvalue()


def font(size):
    try:
        return ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', size)
    except OSError:  # the cloud has no Mac fonts
        return ImageFont.load_default(size)


def label(d, xy, text, f, width, fill=(30, 30, 30)):
    while f.getlength(text) > width and len(text) > 4:
        text = text[:-2] + '…'
    d.text(xy, text, fill=fill, font=f)


# --- What an Event is about: its scene's subject and season ------------------------------------------
# An Event's card shows a scene photo of its place made for its subject (a hockey game, a lecture, a sauna
# night) and season (BP app event-photos). The database picks with private.event_subject and
# private.season_of, made from these by `sql`; the self-test fails when the newest migration making them
# differs. BP app's place-photos skill (scenes.py) imports them.

SEASONS = ('winter', 'spring', 'summer', 'fall')
# An event's subject: the first pattern its sport and title match, else its category's. Order matters
# (a "Sauna, Yoga, Ice Bath" night is sauna; a "Jazz Festival" is band, a dance team's "Varsity Jazz" is dance).
# An orchestra is concert, not band: a jazz band photo misread Cathedral's Orchestra Concert (BP app
# event-photos 27, 2026-11-21).
# Fare for All sells food boxes: a market, not a dinner (BP app event-photos 13, 2026-11-02).
SUBJECTS = [
    ('hockey', r'hockey'), ('basketball', r'basketball'), ('wrestling', r'wrestl|matness'),
    ('swimming', r'swim|diving'), ('gymnastics', r'gymnast'), ('volleyball', r'volleyball'),
    ('football', r'football'), ('cross-country', r'cross country'), ('track', r'track and field|track & field'),
    ('running', r'\b5k\b|\b10k\b|fun run|marathon|turkey trot|\bshuffle\b'),
    ('soccer', r'soccer'), ('sauna', r'sauna|ice bath|plunge'), ('yoga', r'yoga|pilates|chi kung|qigong|tai chi'),
    ('dance', r'\bdance|high kick|\bkick\b|varsity jazz|jazz (?:and|&) kick'), ('choir', r'choir|vocal|chorale|singers'),
    ('band', r'\bband\b|jazz|ensemble|\borgan\b|informance|drumming'), ('concert', r'concert|orchestra|symphony'),
    ('academic', r'knowledge bowl|math league|robotics'), ('film', r'\bfilm'),
    ('festival', r'powwow|festival|fashion show'),
    ('theater', r'theat|\bplay\b|musical|mamma mia|mermaid|fall show'),
    ('art-gallery', r'gallery|exhibit|reception|selected works|bible prints'),
    ('worship', r'\bmass\b|prayer|retreat|adoration|sacred|pilgrimage|contemplative|vespers|spirituality'),
    ('meeting', r'council|board meeting|commission|planning board|authority|monthly meeting|work session'),
    ('talk', r'lecture|\btalk|webinar|speaker|poet|keynote|panel|workshop|training|certificate|class\b'),
    ('market', r'\bmarkets?\b|fare for all'), ('crafts', r'paint|stitch|craft|arrangement|porch pot|art club|wreath'),
    ('games', r'trivia|bingo|raffle|puzzle|board game|game night|game competition|keys for cash'),
    ('blood-drive', r'blood drive'), ('outdoors', r'hike|tracking|arboretum|conservation|luminary'),
    ('shopping', r'black friday|pink friday|days of giving|holiday launch|holiday collection|open house|boo-tique|twinkle'),
    ('library', r'learning commons|popcorn|paws for'), ('dinner', r'gala|dinner|banquet'),
    ('party', r'party|haunted'),
    # Last, so a word before them wins (a golf outing dinner is dinner). A game reads only its sport: these
    # name a game's action photo (BP app game-card 43).
    ('baseball', r'baseball'), ('softball', r'softball'), ('lacrosse', r'lacrosse'), ('tennis', r'tennis'), ('golf', r'golf'),
]
BY_CATEGORY = {'watch_sports': 'sports', 'play_sports': 'sports', 'live_music': 'concert', 'art_theater': 'theater',
               'faith': 'worship', 'books': 'library', 'health': 'health', 'festivals': 'festival',
               'markets': 'market', 'families_kids': 'kids', 'outdoors': 'outdoors', 'dining': 'dinner',
               'crafts': 'crafts', 'games': 'games', 'town_meetings': 'meeting', 'campus': 'campus', 'bars': 'bar',
               'volunteering': 'volunteer'}
MIGRATIONS = Path(__file__).resolve().parents[2] / 'supabase' / 'migrations'


# An exhibit: an art show, gallery exhibit or museum show (BP app event-photos 24). When the title names no subject,
# an About or a place in these words makes it art-gallery, not its category's theater (BP app event-photos 26: "Bréagán"
# in the Alice R. Rogers and Target Galleries), so it never shows another show's scene. The dig's is_exhibit reads the
# same words, title included.
EXHIBIT = r'\bexhibit|\bart show|\bgaller(?:y|ies)\b'


def subject(title, sport=None, category=None, about=None, place=None):
    text = f'{sport or ""} {title or ""}'.lower()
    return next((s for s, pat in SUBJECTS if re.search(pat, text)),
                'art-gallery' if re.search(EXHIBIT, f'{about or ""} {place or ""}'.lower())
                else BY_CATEGORY.get(category or '', 'place'))


def is_exhibit(e):
    """An art show, gallery exhibit or museum show: its title or About says so, or it is held in a gallery."""
    return re.search(EXHIBIT, f"{e.get('title') or ''} {e.get('description') or ''} {e.get('location') or ''}".lower()) is not None


def season(d):
    """Minnesota's seasons by month: December to February is winter."""
    return SEASONS[(date.fromisoformat(str(d)[:10]).month % 12) // 3]


# Which Events the picture steps leave out (BP app codebase-health-2 07). Not write_judged.is_game, the writer's
# "a game between two teams": a game whose other team isn't in `teams` is a game there and a plain card here.
# The game card: a sport and both teams known, as private.event_game decides (the self-test fails when its newest
# migration says otherwise). It never takes an Event photo: only its team's action photo (game_photos.py). The read-only query role can't call private.event_game,
# so the skill's SQL says GAME_CARD_SQL, for a club_events row named e.
GAME_CARD_SQL = 'coalesce(cardinality(e.team_ids) = 2 and e.sport is not null, false)'
GAME_CARD_RULE = 'cardinality(p_team_ids) = 2 and p_sport is not null'  # private.event_game's own words
# A sport, a game card or a meet has no photo of its own yet (Jesse, 2026-10-30: "dont worry about games for now"),
# dance teams included (Jesse, 2026-11-02); its card shows the scene pool. `sports` is a sports category's fallback.
SPORTS = ('hockey', 'basketball', 'wrestling', 'swimming', 'gymnastics', 'volleyball', 'football', 'cross-country',
          'track', 'soccer', 'baseball', 'softball', 'lacrosse', 'tennis', 'golf', 'dance', 'sports')


def game_card(e):
    return e.get('sport') is not None and len(e.get('team_ids') or []) == 2


# A special game is looked at for a photo of its own when its card shows no logos (BP app event-photos 22; Jesse,
# 2026-11-16: "we only show photos for special games season starters or playoffs ect. if we can find good ones"): the
# SJU NCAA playoff's own trophy photo. The picker still says none when nothing good is found.
SPECIAL = (r'playoff|post-?season|\bsections?\b|state (?:tourn|champ|meet|final|qualif)|champion|\bncaa\b|'
           r'\b(?:semi-?|quarter-?)?finals?\b|opener|home ?coming|senior night')


def is_special(e):
    return re.search(SPECIAL, (e.get('title') or '').lower()) is not None


def is_sport(e):
    """No photo of its own: the morning's photo step (event_photos.py) and the skill's review page (check.py). A game
    card never; a sport without logos unless it's special."""
    return game_card(e) or (subject(e.get('title'), e.get('sport'), e.get('category'), e.get('description'),
                                      e.get('location')) in SPORTS and not is_special(e))


# Events Jesse took off photos: each stays the small card with its logo, on every date (BP app event-photos 37;
# 2026-12-27, the Knights' breakfast: "opt out of the photo for this ... just have that icon instead"). Its place, a
# word in its title, and words in its title or About, since two calendars list it under two titles.
NO_PHOTO = (('church-jospehs-st', 'breakfast', 'knights of columbus'),)


def no_photo(e):
    """The morning's photo step (event_photos.py) never looks for a photo or a flyer for this Event: a sport
    (is_sport), or one Jesse took off photos."""
    title = (e.get('title') or '').lower()
    text = f"{title} {(e.get('description') or '').lower()}"
    return is_sport(e) or any(e.get('place_entry_id') == at and word in title and words in text
                              for at, word, words in NO_PHOTO)


def _q(s):
    return "'" + s.replace("'", "''") + "'"


def subject_sql():
    """SUBJECTS as the database's private.event_subject, so the picker and the skill agree.
    Postgres regex spells a word edge \\y (its \\b is a backspace). A pattern of plain words is checked with
    `like`: 34 regexes outgrow Postgres's cache of 32, so each call compiled them all again. plpgsql keeps the
    function planned for the session; a SQL one inside event_picture was planned again on every call
    (BP app town-feed 81: 0.7 ms a call)."""
    def when(s, pat):
        pat = pat.replace(chr(92) + 'b', chr(92) + 'y')
        if re.search(r'[\\()?\[\]^$.*+{}]', pat):
            return f"    when t.x ~ {_q(pat)} then {_q(s)}"
        return f"    when t.x like any (array[{', '.join(_q('%' + w + '%') for w in pat.split('|'))}]) then {_q(s)}"
    whens = '\n'.join(when(s, pat) for s, pat in SUBJECTS)
    cats = ', '.join(f'{_q(k)}, {_q(v)}' for k, v in BY_CATEGORY.items())
    exhibit = _q(EXHIBIT.replace(chr(92) + 'b', chr(92) + 'y'))
    return f"""create or replace function private.event_subject(p_title text, p_sport text, p_category text,
                                                 p_about text default null, p_place text default null)
returns text
language plpgsql
immutable
set search_path = public
as $$
begin
  return (
  select case
{whens}
    when lower(coalesce(p_about, '') || ' ' || coalesce(p_place, '')) ~ {exhibit} then 'art-gallery'
    else coalesce(jsonb_build_object({cats}) ->> p_category, 'place')
  end
  from (select lower(coalesce(p_sport, '') || ' ' || coalesce(p_title, '')) as x) t
  );
end
$$;"""


def season_sql():
    """season() as the database's private.season_of."""
    return f"""create or replace function private.season_of(p_date date)
returns text
language sql
immutable
as $$
  select (array[{', '.join(map(_q, SEASONS))}])[(extract(month from p_date)::int % 12) / 3 + 1]
$$;"""


def made_by_migrations(name, folder=MIGRATIONS):
    """The SQL the database runs today for function <name>: the last create, drop or alter of it in the
    newest migration that has one. A drop, a rename, or a create in another shape (a $function$ tag, a
    language after the body) is an error, never a quiet fall back to an older copy."""
    schema, fn = name.split('.')
    who = rf'"?{schema}"?\s*\.\s*"?{fn}"?(?![\w"])'
    said = re.compile(rf'\b(create|drop|alter)\s+(?:or\s+replace\s+)?function\s+(?:if\s+exists\s+)?{who}', re.I)
    made = re.compile(rf'create\s+(?:or\s+replace\s+)?function\s+{who}\s*\(.*?(\$\w*\$).*?\1[^;]*;', re.I | re.S)
    last = None
    for p in sorted(folder.glob('*.sql')):
        text = p.read_text()
        for m in said.finditer(text):
            last = p, text, m
    if last is None:
        raise FileNotFoundError(f'no migration in {folder} makes {name}: run from a whole checkout, not sources/ alone')
    p, text, m = last
    whole = made.match(text, m.start())
    if m.group(1).lower() != 'create' or not whole:
        raise ValueError(f'{p.name} ends with a {m.group(1)} of {name} this check cannot read: '
                         'write it as `place_photos.py sql` prints it')
    return whole.group(0)


def same_sql(a, b):
    return a.strip() == b.strip()


# --- The database ------------------------------------------------------------------------------------

_db = None


def db():
    """The shared client (db.py), made on first use so a run that never writes needs no key."""
    global _db
    if _db is None:
        _db = Db(timeout=60)
    return _db


class Unsent:
    """An Adapter that sends nothing and keeps each call: a dry run and the self-tests see exactly what a
    save would send. `url` is the project's, so a public link reads as the real one."""

    def __init__(self, url):
        self.url, self.calls = url.rstrip('/'), []

    def rest(self, method, path, body=None, prefer=None):
        self.calls.append((method, path, body))
        return [] if method == 'GET' else None

    def storage_put(self, path, data, content_type='image/webp'):
        self.calls.append(('PUT', path, data))

    def storage_overwrite(self, path, data, content_type):
        self.calls.append(('OVERWRITE', path, data))


KINDS = ('photo', 'logo', 'scene', 'event', 'flyer', 'news', 'action')  # action: a team's game photo, entry 'team-<id>' (game-card 41)
EVENT_KINDS = ('event', 'flyer')  # an Event's own picture: it names its Event and takes no slot of its place
NAMED_KINDS = EVENT_KINDS + ('news',)  # an Event's or a News's own picture (town-feed 53): it names its item, in no slot


def save_picture(db, im, kind, source_url, *, town, entry_id=None, events=(), rows=None, replaces=None,
                 status='live', name='', **more):
    """The one way a picture is saved, by every writer (the morning's Event photos, the monthly refresh's
    proposals, the skill's place photos and scenes): WebP (a logo square and see-through, anything else at
    most LONG_SIDE), at <town>/<entry>/<kind>-[<name>-]<hash>.webp in the places bucket (an Event's under
    <town>/events/), uploaded once (the same file from an interrupted run is fine), with its width and height.

    A place's photo, logo or scene (`entry_id`) takes the slot after the place's live and proposed ones, or with
    `replaces` (a live row's id) that row's slot, as a proposal; a file the place already has, live or retired,
    is not saved again. `rows` are the place's place_photos rows (id, url, position, status, kind), read through
    `db` when not given; what is saved is added to them, so the next save sees it. An Event's photo or flyer
    (`events`: [(event id, its place's entry id)]) is one file and a row per Event, in no slot. `more` are the
    row's other columns (credit, description, hue, subjects, seasons, proposed_by): None leaves a column's default.
    A News's photo (kind 'news', BP app town-feed 53) is the same with `events` naming the News: [(its id, its
    place's entry id)], saved under <town>/news/ and tied by news_id.
    `db` is the Adapter: db.py's Db, or Unsent. Returns the rows sent, [] when the file is already there."""
    named = kind in NAMED_KINDS
    if kind not in KINDS or named != bool(events) or named == bool(entry_id):
        raise ValueError(f'a {kind} names {"its Events or News" if named else "one place"}')
    data = webp(im, logo=kind == 'logo')
    width, height = Image.open(io.BytesIO(data)).size  # the Town card takes the photo's shape before it loads
    folder = 'news' if kind == 'news' else 'events' if named else entry_id
    path = f"{town}/{folder}/{kind}-{name[:70] + '-' if name else ''}{hashlib.sha1(data).hexdigest()[:10]}.webp"
    url = f'{db.url}/storage/v1/object/public/places/{urllib.parse.quote(path)}'
    row = {'town': town, 'url': url, 'source_url': source_url, 'kind': kind, 'status': status, 'width': width,
           'height': height, **{k: v for k, v in more.items() if v is not None}}
    if named:
        out = [{'entry_id': e, 'news_id' if kind == 'news' else 'event_id': ev, **row} for ev, e in events]
    else:
        if rows is None:
            rows = db.rest('GET', 'place_photos?select=id,url,position,status,kind'
                                  f'&entry_id=eq.{urllib.parse.quote(entry_id)}')
        if any(r['url'] == url for r in rows):
            return []
        if replaces is not None:
            old = next((r for r in rows if r.get('id') == replaces and r['status'] == 'live'), None)
            if not old:
                raise ValueError(f'row {replaces} is not a live row of {entry_id}')
            position, row['status'] = old['position'], 'proposed'
        else:
            taken = [r['position'] for r in rows if r['status'] != 'retired' and r.get('kind') not in NAMED_KINDS]
            position = max(taken) + 1 if taken else 0
        out = [{'entry_id': entry_id, 'position': position, **row}]
    try:
        db.storage_put(f'places/{path}', data, 'image/webp')
    except DbError as x:
        if x.status not in (400, 409):  # the same file from an earlier, interrupted run
            raise
    db.rest('POST', 'place_photos', out, 'return=minimal')
    if not named:
        rows += out
    return out


def retire(db, ids, by, why):
    """The one way a picture comes down, by every writer: public.retire_pictures marks its rows retired with when,
    `by` (the skill or step) and `why` (a few words). What the card shows falls back in the database (event_picture,
    place_picture read only live rows), and the same file is never saved again (save_picture). The Watch key takes
    down only a live pick of the morning's photo step or the dig, or a team's action photo; the master key any live
    picture, or declines a proposal.
    `db` is the Adapter: db.py's Db, or Unsent. Returns how many came down (None from Unsent)."""
    ids = [int(i) for i in ids]
    if not by.strip() or not why.strip():
        raise ValueError('a picture comes down with who and why')
    if not ids:
        return 0
    return db.rest('POST', 'rpc/retire_pictures', {'p_ids': ids, 'p_by': by.strip(), 'p_why': why.strip()})


# --- The monthly check ----------------------------------------------------------------------------

deadline, late = run.deadline, run.late  # timed parts, as the morning job's
PAGE_ALONE = 'page answers; its pictures not read'


def too_slow_to_read(urls):
    """A Forum Communications paper's story (St. Cloud LIVE, West Central Tribune): 40+ pictures at 10 seconds each.
    Reading them took 97 minutes for 83 of 143 pages (2026-11-05), and of its 63 scenes read, 34 were found, none
    was shown changed and 29 ran out of time. A story keeps its photos; its page going is what happens."""
    return any('//cdn.forumcomm.com/' in u for u in urls)


def check(logos=False, rows=None, minutes=None, scenes=False):
    """Every live photo (or logo, or scene) against its page: .runs/photos/check-<kind>.json, one row each
    with its verdict. Changes nothing. `rows` lets the skill pass its own read of the table. With `minutes`,
    it reads pages for about that long and saves them (.runs/photos/pages-<kind>.json); run it again
    until it prints its summary (a cloud command must end within 10 minutes)."""
    kind_ = 'logo' if logos else 'scene' if scenes else 'photo'
    flag = ' --logos' if logos else ' --scenes' if scenes else ''
    stop = deadline(minutes)
    if rows is None:
        rows = db().rest('GET', f'place_photos?select=id,entry_id,position,url,source_url,credit,added_at,description'
                          f'&status=eq.live&kind=eq.{kind_}&order=entry_id,position')
    skipped = [r for r in rows if r['credit'] == WALK_CREDIT or SOCIAL.search(urllib.parse.urlparse(r['source_url']).netloc)]
    rows = [r for r in rows if r not in skipped]
    tmp = OUT / 'check'
    tmp.mkdir(parents=True, exist_ok=True)
    saved_f = OUT / f'pages-{kind_}.json'
    saved = json.loads(saved_f.read_text()) if saved_f.exists() else {}
    if saved.get('day') != str(date.today()):
        saved = {'day': str(date.today()), 'hashes': {}, 'pages': {}, 'tries': {}}
    for r in rows:
        if str(r['id']) not in saved['hashes']:
            with urllib.request.urlopen(r['url'], timeout=30) as f:
                im = Image.open(io.BytesIO(f.read()))
                saved['hashes'][str(r['id'])] = dhash(drawn(im) if logos else im)
        r['hash'] = saved['hashes'][str(r['id'])]
    pages = {}
    for r in rows:
        pages.setdefault(r['source_url'], []).append(r)

    def read(item):
        """(page, its pictures' fingerprints or None, why, whether every picture answered); None when
        the part's time ran out first."""
        n, (page, mine) = item
        if late(stop):
            return None
        try:
            _, html = run.fetch(page)
            base = run.final_url.get(page, page)
        except urllib.error.HTTPError as x:
            return page, None, f'HTTP {x.code}', x.code in (404, 410)
        except Exception as x:
            return page, None, str(x)[:80], False
        urls = (logo_urls(html, base)[:6] if logos else []) + photo_urls(from_page(html, base))
        if scenes and too_slow_to_read(urls):
            return page, [r['hash'] for r in mine], PAGE_ALONE, True
        hashes, failed = [], 0
        for i, u in enumerate(urls):
            if late(stop, 180):
                if saved['tries'].get(page):  # its second part out of time too: what it read stands
                    failed += 1
                    break
                saved['tries'][page] = 1
                return None  # read again in the next part
            if i == 40:
                failed += 1  # a page with this many pictures: the rest stay unread
                break
            for attempt in (1, 2):  # a slow server gets a second try
                try:
                    download(u, tmp / f'{n}-{i}.png')
                    im = Image.open(tmp / f'{n}-{i}.png')
                    hashes.append(dhash(drawn(im) if logos else im))
                    break
                except urllib.error.HTTPError as x:
                    if x.code in (404, 410):
                        break  # a dead picture link: that picture is gone
                    failed += attempt == 2
                except RuntimeError:
                    break  # robots refuses it, or an SVG: never one of the photos
                except Exception:
                    failed += attempt == 2
            if all(any(same_picture(r['hash'], h) for h in hashes) for r in mine):
                break  # every saved picture from this page is found: no need to read the rest
        if not hashes:  # a page built in the browser shows a plain read no pictures: that proves nothing
            return page, hashes, 'no pictures readable on the page', False
        return page, hashes, f'{failed} pictures did not answer' if failed else None, not failed
    todo = [(n, item) for n, item in enumerate(pages.items()) if item[0] not in saved['pages']]
    with cf.ThreadPoolExecutor(6) as pool:
        for got in pool.map(read, todo):
            if got:
                saved['pages'][got[0]] = got[1:]
    saved_f.write_text(json.dumps(saved))
    left = [p for p in pages if p not in saved['pages']]
    if left:
        print(f"{len(pages) - len(left)} of {len(pages)} pages read; run check{flag} again")
        return None
    today = date.today()
    out = []
    for r in rows:
        hashes, why, complete = saved['pages'][r['source_url']]
        out.append({k: r[k] for k in ('id', 'entry_id', 'position', 'url', 'source_url', 'credit', 'added_at', 'hash')}
                   | {'kind': kind_, 'description': r.get('description'),
                      'verdict': verdict(r | {'kind': kind_}, hashes, today, complete), 'why': why})
    by = Counter(o['verdict'] for o in out)
    alone = sum(o['why'] == PAGE_ALONE for o in out)
    print(f"{len(out)} live {kind_}s checked against {len(pages)} pages: {by['ok']} ok"
          f"{f' ({alone} by their page answering: a news story, its pictures too slow to read)' if alone else ''}, {by['changed']} changed, "
          f"{by['gone']} page gone, {by['old']} over a year old, {by['unsure']} unsure (their page or pictures "
          f"didn't answer); {len(skipped)} skipped (walk or social)")
    for o in out:
        if o['verdict'] != 'ok':
            print(f"  {o['verdict']:8} {o['entry_id']} (row {o['id']}, {kind_} {o['position']}) {o['source_url']}"
                  + (f" ({o['why']})" if o['why'] else '') + (f" \"{o['description']}\"" if o['description'] else ''))
    (OUT / f'check-{kind_}.json').write_text(json.dumps(out, indent=1))
    return out


def without_photo(entries):
    """Every place people see that still has no real photo (Jesse, 2026-10-18: re-read every month, the
    first pass missed some): app places and the places upcoming found events happen at, each with
    its pages (the app's website and the registry's)."""
    places = db().rest('GET', 'places?select=entry_id,links&entry_id=not.is.null')
    events = db().rest('GET', f'club_events?select=place_entry_id&source_uid=not.is.null'
                        f'&event_date=gte.{date.today()}&place_entry_id=not.is.null')
    have = {r['entry_id'] for r in db().rest('GET', 'place_photos?select=entry_id&kind=eq.photo'
                                              '&status=in.(live,proposed)')}
    sites = {}
    for p in places:
        sites.setdefault(p['entry_id'], []).extend(l['url'] for l in p['links'] or [] if l.get('kind') == 'website')
    for e in {r['place_entry_id'] for r in events}:
        sites.setdefault(e, [])
    out = []
    for eid in sorted(set(sites) - have):
        e = entries.get(eid, {})
        pages = sites[eid] + [s['url'] for s in e.get('sources') or []
                              if s.get('kind') == 'website' and s.get('url', 'TODO') != 'TODO']
        out.append({'entry_id': eid, 'pages': list(dict.fromkeys(pages))})
    return out


def candidates(minutes=None):
    """For each stale photo in check-photo.json, the pictures on its page now (for a free photo, Commons' for
    the place's name), and for each place still without a real photo, the pictures on its pages;
    downloaded as .runs/photos/<key>/c<n>.png (the place's live photos left out) and drawn on numbered
    contact sheets. <key> is the stale row's id, or the entry id of a place with no photo. With
    `minutes`, like check: run it again until it draws the sheets."""
    stop = deadline(minutes)
    import registry
    entries = {e['id']: e for e in registry.load(registry.find_root(Path(__file__).parent))[0]}
    names = {k: e['_name'] for k, e in entries.items()}
    stale = [r for r in json.loads((OUT / 'check-photo.json').read_text()) if r['verdict'] in ('changed', 'gone', 'old')]
    jobs = [{'key': str(r['id']), 'entry_id': r['entry_id'], 'position': r['position'], 'verdict': r['verdict'],
             'hash': r['hash'], 'pages': [r['source_url']]} for r in stale]
    jobs += [{'key': w['entry_id'], 'entry_id': w['entry_id'], 'position': None, 'verdict': 'no photo yet',
              'hash': None, 'pages': w['pages']} for w in without_photo(entries)]
    live = db().rest('GET', 'place_photos?select=entry_id,url&status=in.(live,proposed)')
    done_f = OUT / 'candidates.json'
    result = json.loads(done_f.read_text()) if done_f.exists() else {}
    if result.get('_day') != str(date.today()):
        result = {'_day': str(date.today())}
    for r in jobs:
        if r['key'] in result:
            continue
        if late(stop):
            break
        folder = OUT / r['key']
        folder.mkdir(parents=True, exist_ok=True)
        # Every place's live photos, not just this one's: a picture another place already shows is
        # that place's, not this one's (2026-10-24: Frontgate showed Five Star Transport's trucks).
        known = ([r['hash']] if r['hash'] is not None else []) + live_hashes(live)
        found, why = [], None
        for page in r['pages']:
            try:
                if 'commons.wikimedia.org' in page:
                    found += commons(f"{names.get(r['entry_id'], r['entry_id'])} Minnesota")
                else:
                    _, html = run.fetch(page)
                    found += [{'url': u, 'page': page, 'source': 'site'}
                              for u in photo_urls(from_page(html, run.final_url.get(page, page)))[:12]]
            except Exception as x:
                why = str(x)[:80]
        if not r['pages']:
            why = 'no website to read'
        cands = []
        for f in found:
            n = len(cands) + 1
            try:
                w, h = download(f['url'], folder / f'c{n}.png')
                im = Image.open(folder / f'c{n}.png')
            except Exception:
                continue
            if not new_photo(dhash(im), w, h, known):
                (folder / f'c{n}.png').unlink()
                continue
            cands.append({**f, 'n': n, 'px': [w, h], 'kind': kind(im)})
        result[r['key']] = {'entry_id': r['entry_id'], 'name': names.get(r['entry_id'], r['entry_id']),
                            'position': r['position'], 'verdict': r['verdict'], 'why': why, 'cands': cands}
        done_f.write_text(json.dumps(result, indent=1, ensure_ascii=False))
    done_f.write_text(json.dumps(result, indent=1, ensure_ascii=False))
    left = [r for r in jobs if r['key'] not in result]
    if left:
        print(f'{len(jobs) - len(left)} of {len(jobs)} read; run candidates again')
        return None
    result = {k: v for k, v in result.items() if not k.startswith('_')}
    files = sheets(result)
    print(f"{len(stale)} stale photos, {len(jobs) - len(stale)} places without a photo; "
          f"{sum(1 for v in result.values() if v['cands'])} with candidates; sheets:", *files)
    for k, v in result.items():
        if not v['cands']:
            print(f"  {v['name']} ({k}): nothing found" + (f" ({v['why']})" if v['why'] else ''))
    return result


def new_photo(h, w, height, known):
    """A candidate worth showing: big enough, and not a picture any place already shows."""
    return min(w, height) >= MIN_PHOTO and not any(same_picture(h, k) for k in known)


def live_hashes(live):
    """The fingerprints of these live photos, kept for the day in .runs/photos/live-hashes.json."""
    f = OUT / 'live-hashes.json'
    saved = json.loads(f.read_text()) if f.exists() else {}
    if saved.get('_day') != str(date.today()):
        saved = {'_day': str(date.today())}
    for x in live:
        if x['url'] not in saved:
            try:
                with urllib.request.urlopen(x['url'], timeout=30) as r:
                    saved[x['url']] = dhash(Image.open(io.BytesIO(r.read())))
            except Exception:
                continue
    f.write_text(json.dumps(saved))
    return [saved[x['url']] for x in live if x['url'] in saved]


def live_sheets(per=24, cols=6):
    """Every live photo, numbered by its row id and place, on .runs/photos/live-<n>.png: the monthly
    look for photos that slipped through (a video still, an ad, another company's watermark)."""
    rows = db().rest('GET', 'place_photos?select=id,entry_id,url&status=eq.live&kind=eq.photo&order=entry_id,position')
    tw, th = 240, 180
    files = []
    for s in range(0, len(rows), per):
        sheet = Image.new('RGB', (cols * tw, -(-len(rows[s:s + per]) // cols) * (th + 20)), 'white')
        d = ImageDraw.Draw(sheet)
        for i, r in enumerate(rows[s:s + per]):
            x, y = (i % cols) * tw, (i // cols) * (th + 20)
            try:
                with urllib.request.urlopen(r['url'], timeout=30) as f:
                    im = Image.open(io.BytesIO(f.read())).convert('RGB')
                im.thumbnail((tw - 4, th))
                sheet.paste(im, (x + (tw - im.width) // 2, y))
            except Exception:
                pass
            label(d, (x + 2, y + th + 2), f"{r['id']} {r['entry_id']}", font(12), tw - 4)
        f = OUT / f'live-{s // per + 1}.png'
        sheet.save(f)
        files.append(str(f))
    print(f'{len(rows)} live photos on', *files)
    return files


def sheets(result, per=6, cols=5):
    """Contact sheets, one block per stale photo: every candidate numbered, with its size and kind."""
    tw, th, gap = 300, 210, 8
    blocks = [(rid, v) for rid, v in result.items() if v['cands']]
    files = []
    for s in range(0, len(blocks), per):
        chunk = blocks[s:s + per]
        height = 10 + sum(34 + -(-len(v['cands']) // cols) * (th + 24) for _, v in chunk)
        sheet = Image.new('RGB', (cols * (tw + gap) + gap, height), 'white')
        d = ImageDraw.Draw(sheet)
        y = 10
        for rid, v in chunk:
            label(d, (gap, y + 4), f"{v['name']}  (key {rid}, {v['verdict']})", font(20), cols * (tw + gap))
            y += 34
            for i, c in enumerate(v['cands']):
                x, cy = gap + (i % cols) * (tw + gap), y + (i // cols) * (th + 24)
                d.rectangle([x, cy, x + tw, cy + th], fill=(236, 236, 236))
                im = Image.open(OUT / rid / f"c{c['n']}.png").convert('RGBA')
                im.thumbnail((tw, th))
                sheet.paste(im, (x + (tw - im.width) // 2, cy + (th - im.height) // 2), im)
                d.rectangle([x, cy, x + 34, cy + 28], fill='black')
                d.text((x + 6, cy + 2), str(c['n']), fill='white', font=font(22))
                label(d, (x, cy + th + 3), f"{c['px'][0]}×{c['px'][1]}  {c['kind']}" + (f"  {c['licence']}" if c.get('licence') else ''),
                      font(13), tw, (90, 90, 90))
            y += -(-len(v['cands']) // cols) * (th + 24)
        f = OUT / f'sheet-{s // per + 1}.png'
        sheet.save(f)
        files.append(str(f))
    return files


def propose(key, n):
    """Candidate n, uploaded and saved as a proposal (status 'proposed', which the app never reads): a
    stale row's in that row's slot, a first photo after the place's live rows. Jesse's yes on the
    review page swaps it in (the skill's `swap`)."""
    v = json.loads((OUT / 'candidates.json').read_text())[str(key)]  # KeyError: not a key on the sheets
    c = next(x for x in v['cands'] if x['n'] == n)
    stale = v['position'] is not None  # a stale photo's key is its row id; a first photo's, its entry id
    saved = save_picture(db(), Image.open(OUT / str(key) / f'c{n}.png'), 'photo', c['page'], town=TOWN,
                         entry_id=v['entry_id'], replaces=int(key) if stale else None, status='proposed',
                         credit=credit(c), proposed_by='the monthly refresh')
    if not saved:
        sys.exit(f"{v['entry_id']}: candidate {n} is already saved for it (live, proposed or retired: a declined one stays down)")
    print(f"{v['entry_id']}: proposed" + (f" in place of row {key}" if stale else ' as its first photo')
          + f" (position {saved[0]['position']})")


def takedown(row_id, reason):
    """A live photo that isn't a real one, saved as a take-down pick (public.photo_takedowns) for Jesse's
    review page. Nothing comes down here. One pick per photo, ever: a photo he kept stays kept."""
    row = db().rest('GET', f'place_photos?select=entry_id&status=eq.live&id=eq.{int(row_id)}')
    if not row:
        sys.exit(f'row {row_id} is not a live photo')
    added = db().rest('POST', 'photo_takedowns?on_conflict=photo_id',
                      [{'photo_id': int(row_id), 'reason': reason.strip(), 'proposed_by': 'the monthly refresh'}],
                      'return=representation,resolution=ignore-duplicates')
    print(f"{row[0]['entry_id']}: row {row_id} " + ('asked to take down' if added else 'was asked about before'))


# --- Self-test ------------------------------------------------------------------------------------

def _later_migration_fails(sql, changed=False):
    """The real migrations plus one newer file holding `sql`: does the drift check refuse it? With
    `changed`, the newer file is readable and the check must see that it differs from the generator."""
    import shutil
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for p in MIGRATIONS.glob('*.sql'):
            shutil.copy(p, folder)
        (folder / '99991231235959_later.sql').write_text(sql + '\n')
        try:
            differs = not same_sql(made_by_migrations('private.event_subject', folder), subject_sql())
            return changed and differs
        except ValueError:
            return not changed


def _saves():
    """save_picture through the Unsent Adapter: a place photo, a proposal, a logo, a scene and a flyer."""
    def raises(f):
        try:
            f()
        except (ValueError, DbError):
            return True
        return False

    def is_webp(data):
        return data[:4] == b'RIFF' and data[8:12] == b'WEBP'

    db_ = Unsent('https://db.example/')
    big = Image.effect_noise((2400, 1200), 60).convert('RGB')
    other = Image.effect_noise((900, 1200), 40).convert('RGB')
    rows = [{'id': 7, 'url': 'x', 'position': 0, 'status': 'live', 'kind': 'photo'},
            {'id': 8, 'url': 'y', 'position': 4, 'status': 'retired', 'kind': 'photo'},
            {'id': 9, 'url': 'z', 'position': 2, 'status': 'live', 'kind': 'event'}]
    photo = save_picture(db_, big, 'photo', 'https://bakery.com/', town='st-joseph', entry_id='bakery', rows=rows,
                         credit=None)
    (_, put, data), (_, table, sent) = db_.calls
    again = save_picture(db_, big, 'photo', 'https://bakery.com/', town='st-joseph', entry_id='bakery', rows=rows)
    second = save_picture(db_, other, 'photo', 'https://bakery.com/', town='st-joseph', entry_id='bakery', rows=rows)
    proposal = save_picture(db_, big.rotate(90, expand=True), 'photo', 'https://bakery.com/', town='st-joseph',
                            entry_id='bakery', rows=rows, replaces=7, proposed_by='the monthly refresh')
    rows[-1] = {**rows[-1], 'status': 'retired'}  # the proposal, retired: its file stays retired
    retired_again = save_picture(db_, big.rotate(90, expand=True), 'photo', 'x', town='st-joseph', entry_id='bakery',
                                 rows=rows)
    logo = Unsent('https://db.example')
    save_picture(logo, Image.new('RGBA', (120, 60), (220, 30, 30, 255)), 'logo', 'https://bakery.com/', town='st-joseph',
                 entry_id='bakery', hue=0)
    scene = Unsent('https://db.example')
    save_picture(scene, other, 'scene', 'https://news.com/a', town='st-joseph', entry_id='arena',
                 rows=[{'id': 1, 'url': 'e', 'position': 0, 'status': 'live', 'kind': 'flyer'}],
                 name='hockey-players-battle-for-the-puck', description='Players battle for the puck',
                 subjects=['hockey', 'boys'], seasons=[])
    flyer = Unsent('https://db.example')
    save_picture(flyer, other, 'flyer', 'https://facebook.com/p/1', town='st-joseph',
                 events=[('ev1', 'bakery'), ('ev2', 'unplaced')], description='Pizza night schedule', credit='Bakery')
    news = Unsent('https://db.example')
    save_picture(news, other, 'news', 'https://instagram.com/p/1', town='st-joseph', events=[('n1', 'joetown')],
                 description='Four friends in the new tees', credit='JoeTown')
    slot_rows = [{'id': 1, 'url': 'n', 'position': 0, 'status': 'live', 'kind': 'news'}]
    after_news = save_picture(Unsent('https://db.example'), big, 'photo', 'x', town='st-joseph', entry_id='joetown',
                              rows=slot_rows)

    class Taken(Unsent):
        def __init__(self, status):
            super().__init__('https://db.example')
            self.status = status

        def storage_put(self, path, data, content_type='image/webp'):
            raise DbError('POST', path, self.status, 'Duplicate')
    taken = Taken(409)
    save_picture(taken, other, 'photo', 'x', town='st-joseph', entry_id='bakery', rows=[])
    return [
        ('a place photo: WebP at most 2000 px at <town>/<entry>/photo-<hash>.webp, its size, its public link, '
         'a None column left to its default',
         put.startswith('places/st-joseph/bakery/photo-') and put.endswith('.webp') and is_webp(data)
         and Image.open(io.BytesIO(data)).size == (2000, 1000) and table == 'place_photos'
         and sent == photo and len(sent) == 1 and 'credit' not in sent[0]
         and {k: sent[0][k] for k in ('entry_id', 'kind', 'status', 'width', 'height', 'source_url')}
         == {'entry_id': 'bakery', 'kind': 'photo', 'status': 'live', 'width': 2000, 'height': 1000,
             'source_url': 'https://bakery.com/'}
         and sent[0]['url'] == 'https://db.example/storage/v1/object/public/' + put),
        ("the slot after the place's live and proposed photos (a retired slot is free, an Event's photo takes "
         "none); the next save sees the last; a file the place has, live or retired, isn't saved twice",
         photo[0]['position'] == 1 and again == [] and second[0]['position'] == 2 and retired_again == []
         and len(db_.calls) == 6),
        ('a proposal takes the slot of the live row it replaces; a row not live is refused',
         [(r['position'], r['status'], r['proposed_by']) for r in proposal] == [(0, 'proposed', 'the monthly refresh')]
         and raises(lambda: save_picture(Unsent('https://db.example'), big.rotate(180), 'photo', 'x', town='st-joseph',
                                         entry_id='bakery', rows=rows, replaces=8))),
        ("a logo is square and see-through; with no rows given, the place's rows are read through the Adapter",
         logo.calls[0] == ('GET', 'place_photos?select=id,url,position,status,kind&entry_id=eq.bakery', None)
         and logo.calls[1][1].startswith('places/st-joseph/bakery/logo-')
         and Image.open(io.BytesIO(logo.calls[1][2])).mode == 'RGBA'
         and len(set(Image.open(io.BytesIO(logo.calls[1][2])).size)) == 1 and logo.calls[2][2][0]['position'] == 0
         and logo.calls[2][2][0]['hue'] == 0),
        ("a scene: named by what it shows, first in its place's slots, with its subjects and seasons",
         scene.calls[0][1].startswith('places/st-joseph/arena/scene-hockey-players-battle-for-the-puck-')
         and {k: scene.calls[1][2][0][k] for k in ('position', 'kind', 'subjects', 'seasons', 'description')}
         == {'position': 0, 'kind': 'scene', 'subjects': ['hockey', 'boys'], 'seasons': [],
             'description': 'Players battle for the puck'}),
        ("an Event's flyer: one file under <town>/events/, a row per Event naming it, in no slot",
         [c[0] for c in flyer.calls] == ['PUT', 'POST'] and flyer.calls[0][1].startswith('places/st-joseph/events/flyer-')
         and [(r['event_id'], r['entry_id'], r['kind'], r['credit']) for r in flyer.calls[1][2]]
         == [('ev1', 'bakery', 'flyer', 'Bakery'), ('ev2', 'unplaced', 'flyer', 'Bakery')]
         and not any('position' in r for r in flyer.calls[1][2])),
        ("a News's photo (town-feed 53): one file under <town>/news/, a row naming the News by news_id, in no slot; "
         "a place photo after it still takes the first slot",
         [c[0] for c in news.calls] == ['PUT', 'POST'] and news.calls[0][1].startswith('places/st-joseph/news/news-')
         and [(r.get('news_id'), r.get('event_id'), r['entry_id'], r['kind'], r['credit']) for r in news.calls[1][2]]
         == [('n1', None, 'joetown', 'news', 'JoeTown')] and not any('position' in r for r in news.calls[1][2])
         and after_news[0]['position'] == 0),
        ('a News photo names its News, not a place',
         raises(lambda: save_picture(Unsent('x'), other, 'news', 'x', town='t', entry_id='joetown'))),
        ('a flyer names its Events, a photo one place',
         raises(lambda: save_picture(Unsent('x'), other, 'flyer', 'x', town='t', entry_id='bakery'))
         and raises(lambda: save_picture(Unsent('x'), other, 'photo', 'x', town='t', events=[('ev1', 'bakery')]))
         and raises(lambda: save_picture(Unsent('x'), other, 'banner', 'x', town='t', entry_id='bakery'))),
        ('a file already uploaded by an interrupted run still gets its row; any other upload error stops it',
         [c[0] for c in taken.calls] == ['POST']
         and raises(lambda: save_picture(Taken(500), other, 'photo', 'x', town='t', entry_id='bakery', rows=[]))),
    ]


def _downloads():
    """download against a fake site, offline on a fake clock: it waits its turn on the server, refuses a
    disallowed URL or an unreadable robots.txt in the same words, and gives a PNG's (w, h)."""
    import http.client, tempfile

    class Clock:
        mono = 100.0

        def monotonic(self):
            return self.mono

        def sleep(self, s):
            self.mono += s

    class Answer(io.BytesIO):
        status, headers = 200, http.client.HTTPMessage()

        def geturl(self):
            return asked[-1][1]
    png, asked = io.BytesIO(), []
    Image.new('RGB', (120, 60), 'red').save(png, 'PNG')

    def urlopen(req, timeout=None, context=None):
        asked.append((clock.mono, req.full_url))
        if req.full_url.endswith('/robots.txt'):
            if 'down.' in req.full_url:
                raise urllib.error.URLError('timed out')
            return Answer(b'User-agent: *\nDisallow: /private/\n')
        return Answer(png.getvalue())
    clock, known = Clock(), (run._robots, run._crawl_delay, run._unreadable, run._server, run._last_hit, run._server_hit)
    saved = run.time, urllib.request.urlopen, run.RETRY_WAIT, [dict(d) for d in known]
    refused, size = [], None
    try:
        run.time = clock
        urllib.request.urlopen, run.RETRY_WAIT = urlopen, 0
        run._server.update({'pics.invalid': '10.0.0.7', 'down.invalid': '10.0.0.8'})
        run._server_hit['10.0.0.7'] = clock.mono
        with tempfile.TemporaryDirectory() as tmp:
            size = download('https://pics.invalid/a.png', Path(tmp) / 'a.png')
            for u in ('https://pics.invalid/private/b.png', 'https://down.invalid/c.png'):
                try:
                    download(u, Path(tmp) / 'b.png')
                except RuntimeError as e:
                    refused.append(str(e))
    finally:
        run.time, urllib.request.urlopen, run.RETRY_WAIT = saved[:3]
        for d, was in zip(known, saved[3]):
            d.clear()
            d.update(was)
    picture = [t for t, u in asked if u == 'https://pics.invalid/a.png']
    return [("download waits a second after the server's last request before asking it",
             bool(picture) and picture[0] - 100.0 >= run.SERVER_GAP),
            ("download gives a PNG's (w, h)", size == (120, 60)),
            ("download refuses a disallowed URL or an unreadable robots.txt in the words 'robots.txt disallows'",
             refused == ['robots.txt disallows', 'robots.txt disallows']
             and not any('private' in u or u.endswith('c.png') for _, u in asked))]


def _retires():
    """retire through the Unsent Adapter: the one database call, and the takes-down it refuses before any call."""
    def refused(*a):
        try:
            retire(Unsent('https://db.example'), *a)
        except ValueError:
            return True
        return False
    sent = Unsent('https://db.example')
    retire(sent, [7, '8'], 'game photos', ' A newer one both helpers said yes to ')
    none = Unsent('https://db.example')
    return [
        ("retire: one call to public.retire_pictures with the ids, who and why",
         sent.calls == [('POST', 'rpc/retire_pictures',
                         {'p_ids': [7, 8], 'p_by': 'game photos', 'p_why': 'A newer one both helpers said yes to'})]),
        ("retire: nothing to take down sends nothing; no who or no why is refused",
         retire(none, [], 'x', 'y') == 0 and none.calls == []
         and refused([7], '', 'why') and refused([7], 'game photos', '  ')),
    ]


def selftest():
    page = ('<meta property="og:image" content="/share.jpg"><img src="/a/storefront.jpg">'
            '<img srcset="/s-300.jpg 300w, /s-1200.jpg 1200w"><div style="background:url(\'/bg.webp\')"></div>'
            '<img src="/img/logo.png"><img data-src="/team-1.png"><img src="/Docs\\41\\park.JPG">')
    found = from_page(page, 'https://x.com/')
    urls = [u for u, _ in found]
    civic = from_page('<img src="data:image/gif;base64,R0" data-delay-load="/ImageRepository/Document?documentID=1641" '
                      'alt="Outside Picnic Tables"><img src="/ImageRepository/Document?documentID=2615" alt="Facebook">'
                      '<img src="/ImageRepository/Document?documentID=2616" alt="Homepage">', 'https://city.gov/x')
    red = Image.new('RGBA', (120, 60), (220, 30, 30, 255))
    rnd = random.Random(1)
    noise = Image.frombytes('RGB', (64, 64), bytes(rnd.randrange(256) for _ in range(64 * 64 * 3)))
    logo_on_white = Image.new('RGB', (400, 200), 'white')
    ImageDraw.Draw(logo_on_white).rectangle([60, 40, 340, 160], fill=(200, 30, 40))
    ImageDraw.Draw(logo_on_white).ellipse([150, 70, 250, 130], fill=(20, 20, 90))
    squared_cut = Image.new('RGBA', (500, 500), (0, 0, 0, 0))
    squared_cut.paste(logo_on_white.crop((60, 40, 341, 161)).convert('RGBA').resize((420, 181)), (40, 160))
    checks = [
        ("a page gives its share picture, img, srcset's biggest, background, lazy src",
         all(f'https://x.com/{u}' in urls for u in ('share.jpg', 'a/storefront.jpg', 's-1200.jpg', 'bg.webp', 'team-1.png',
                                                     'Docs/41/park.JPG'))),
        ('logos and icons are not photos, place-named files go first',
         photo_urls(found + [('https://x.com/i/facebook.png', '')])[:2] == ['https://x.com/a/storefront.jpg', 'https://x.com/team-1.png']
         and not any('logo' in u or 'facebook' in u for u in photo_urls(found))),
        ("a lazy, extension-less <img> counts; its alt text sorts and filters it",
         photo_urls(civic) == ['https://city.gov/ImageRepository/Document?documentID=1641',
                               'https://city.gov/ImageRepository/Document?documentID=2616']),
        ("a Google Sites photo counts and goes first (its link dies in minutes), Google's own badge does not",
         photo_urls([('https://x.com/shop-front.jpg', ''), ('https://lh3.googleusercontent.com/sitesv/AAbc=w1280', ''),
                     ('https://x.com/google-badge.png', '')]) ==
         ['https://lh3.googleusercontent.com/sitesv/AAbc=w1280', 'https://x.com/shop-front.jpg']),
        ('?ver= on a .jpg is one file', len(photo_urls([('https://x.com/a.jpg?ver=1', ''), ('https://x.com/a.jpg?ver=2', '')])) == 1),
        ("a srcset's biggest is found when its links hold commas; src=\"false\" is no picture",
         [u for u, _ in from_page('<img src="false" srcset="https://dyn.mktgcdn.com/p/H/width=500,height=500 500w, '
                                  'https://dyn.mktgcdn.com/p/H/width=960,height=960 960w">', 'https://x.com/p')]
         == ['https://dyn.mktgcdn.com/p/H/width=960,height=960']
         and [u for u, _ in from_page('<img srcset="/a.jpg 1x,/b.jpg 2x"><img srcset="/c.jpg, /d.jpg 2x">', 'https://x.com/')]
         == ['https://x.com/b.jpg', 'https://x.com/d.jpg']),
        ("Yext's resized copy is asked at 2000 px",
         photo_urls([('https://dyn.mktgcdn.com/p/H/width=500,height=500', ''), ('https://dyn.mktgcdn.com/p/H/width=1600,height=1600', '')])
         == ['https://dyn.mktgcdn.com/p/H/width=2000,height=2000']),
        ('a resized WordPress copy becomes its original',
         photo_urls([('https://x.com/wp-content/uploads/p-300x200.jpg', '')]) == ['https://x.com/wp-content/uploads/p.jpg']),
        ("a page's logo file comes before its share picture, a footer's Facebook icon never",
         logo_urls('<meta property="og:image" content="/share.jpg"><img src="/i/facebook-logo.png"><img class="logo" src="/l.svg">',
                   'https://x.com/') == ['https://x.com/l.svg', 'https://x.com/share.jpg']),
        ('a flat fill is a graphic, noise is a photo', kind(red) == 'graphic' and kind(noise) == 'photo'),
        ('a resized, recompressed copy is the same picture; another picture is not',
         same_picture(dhash(noise), dhash(noise.resize((300, 300)))) and not same_picture(dhash(noise), dhash(red))),
        ('a photo is ok, changed, gone, old, or unsure when its page or pictures did not all answer',
         [verdict({'hash': 5, 'added_at': a}, h, date(2026, 10, 18), c) for a, h, c in
          [('2026-10-01', [5], True), ('2026-10-01', [2 ** 40 - 1], True), ('2026-10-01', None, True),
           ('2025-09-01', [5], True), ('2026-10-01', [2 ** 40 - 1], False), ('2026-10-01', None, False)]] ==
         ['ok', 'changed', 'gone', 'old', 'unsure', 'unsure']),
        ('a scene is ok, changed, gone or unsure the same way, and an old one stays ok',
         [verdict({'hash': 5, 'kind': 'scene', 'added_at': a}, h, date(2026, 10, 18), c) for a, h, c in
          [('2026-10-01', [5], True), ('2026-10-01', [2 ** 40 - 1], True), ('2026-10-01', None, True),
           ('2024-09-01', [5], True), ('2026-10-01', None, False)]] ==
         ['ok', 'changed', 'gone', 'ok', 'unsure']),
        ("a Forum paper's story is too slow to read picture by picture; a school's page is not",
         too_slow_to_read(['https://www.stcloudlive.com/a.jpg', 'https://cdn.forumcomm.com/dims4/default/1/x.jpg'])
         and not too_slow_to_read(['https://www.csbsju.edu/a.jpg', 'https://x.com/cdn.forumcomm.com.jpg'])),
        ('a logo is saved square, a photo at most 2000 px',
         Image.open(io.BytesIO(webp(red, logo=True))).size[0] == Image.open(io.BytesIO(webp(red, logo=True))).size[1]
         and max(Image.open(io.BytesIO(webp(Image.new('RGB', (4000, 3000))))).size) == 2000),
        ('a free photo is credited Author · Licence, a site photo not at all',
         credit({'author': 'Tomruen', 'licence': 'CC BY-SA 4.0'}) == 'Tomruen · CC BY-SA 4.0' and credit({}) is None),
        ('a logo cut out and squared is still the logo on its white page',
         same_picture(dhash(drawn(logo_on_white)), dhash(drawn(squared_cut)))),
        ("a candidate another place already shows is left out, as is one too small; a new one is kept",
         not new_photo(dhash(noise.resize((800, 800))), 800, 800, [dhash(noise)])
         and not new_photo(dhash(red), 800, 100, []) and new_photo(dhash(noise), 800, 800, [dhash(red)])),
        ('a Facebook or Instagram page is skipped, a website is not',
         bool(SOCIAL.search('www.facebook.com')) and bool(SOCIAL.search('instagram.com')) and not SOCIAL.search('myfacebookfan.com')),
        ('a sauna night with yoga in its title is sauna', subject('Sauna, Yoga, Ice Bath, Cider', None, 'health') == 'sauna'),
        ('the sport field names the subject', subject('Cathedral vs Foley · JV', 'Boys Basketball') == 'basketball'),
        ('a spring sport is its own subject (game-card 43)', subject('SJU Baseball vs Buena Vista', 'Baseball') == 'baseball'
         and subject('CSB Softball vs Simpson', 'Softball') == 'softball' and subject('x', 'Boys Tennis') == 'tennis'
         and subject('x', "Women's Golf") == 'golf' and subject('x', 'Lacrosse') == 'lacrosse'
         and subject('Golf Outing Dinner') == 'dinner'),
        ('a game with no sport is read from its title', subject('Albany Gymnastics vs Annandale', None, 'watch_sports') == 'gymnastics'),
        ('a jazz festival is band, a powwow is festival', subject('Central Lakes Jazz Festival') == 'band'
         and subject('Ptanyetu Powwow', None, 'festivals') == 'festival'),
        ('organic is not an organ, marketing not a market, attendance not a dance',
         subject('Organic Gardening Workshop') == 'talk' and subject('Holiday Market') == 'market'
         and subject('Marketing 101') == 'place' and subject('Attendance Day') == 'place'
         and subject('An Afternoon of Organ and Voice') == 'band'),
        ("a dance team's jazz and kick meets are dance, a jazz band's concert is band; Fare for All is a market",
         subject('Varsity Jazz', None, 'art_theater') == 'dance' and subject('Junior Varsity Jazz') == 'dance'
         and subject('GRC Jazz and Kick Championship') == 'dance' and subject('Conference Kick') == 'dance'
         and subject('Jazz Ensemble', None, 'live_music') == 'band' and subject('Kickoff Party') == 'party'
         and subject('Fare for All', None, 'markets') == 'market'),
        ('a lecture is talk; a council meeting is meeting', subject('The Nolan Lecture', None, 'faith') == 'talk'
         and subject('City Council Work Session') == 'meeting'),
        ('an orchestra or symphony is concert, never band (event-photos 27)', subject('Orchestra Concert') == 'concert'
         and subject('Orchestra MMEA Preview') == 'concert' and subject('Band Choir Orchestra Concert') == 'choir'
         and subject('Middle School Band') == 'band'),
        ("an About or a place that says exhibit, art show or gallery is art-gallery when the title names nothing; a "
         "title's own subject still wins", subject('Bréagán', None, 'art_theater', 'Irish toys', 'Alice R. Rogers and '
                                                     'Target Galleries, Collegeville') == 'art-gallery'
         and subject('Reflection', None, 'art_theater', 'The senior art show opens') == 'art-gallery'
         and subject('Artist Talk', None, 'art_theater', None, 'Gorecki Gallery') == 'talk'
         and subject('Bréagán', None, 'art_theater') == 'theater'
         and subject('Gingerbread Architecture', None, 'families_kids', 'An optional museum tour follows') == 'kids'
         and is_exhibit({'title': 'Bréagán', 'location': 'Alice R. Rogers and Target Galleries, Collegeville'})
         and not is_exhibit({'title': 'Escape Room: History Heist', 'location': 'Stearns History Museum'})),
        ('nothing matched falls to the category, then the place', subject('7th Grade', None, 'watch_sports') == 'sports'
         and subject('Fall Picture Retakes') == 'place'),
        ('December to February is winter, November fall', season('2026-12-01') == 'winter'
         and season('2027-02-28') == 'winter' and season('2026-11-30') == 'fall'),
        ("the database's private.event_subject and private.season_of are made from these, as their newest "
         "migrations say; one changed word is a difference",
         same_sql(made_by_migrations('private.event_subject'), subject_sql())
         and same_sql(made_by_migrations('private.season_of'), season_sql())
         and not same_sql(made_by_migrations('private.event_subject'), subject_sql().replace("'hockey'", "'hokey'"))),
        ("the game card is private.event_game's rule, as its newest migration says",
         GAME_CARD_RULE in made_by_migrations('private.event_game')
         and game_card({'sport': 'Girls Hockey', 'team_ids': ['sartell', 'buffalo']})
         and not game_card({'sport': None, 'team_ids': None}) and not game_card({'sport': 'Football', 'team_ids': ['a']})),
        ("a game card, a meet or a dance team has no photo of its own, a special game without logos does; a play, a concert or Knowledge Bowl from a school's "
         "activities page does, and so does a Skin tattoo shop",
         is_sport({'title': 'Brainerd Football vs Sartell', 'category': 'watch_sports'})
         and is_sport({'title': 'Nordic Skiing Invite', 'category': 'watch_sports'})
         and is_sport({'title': 'Varsity Jazz', 'category': 'art_theater'}) and is_sport({'title': 'Youth dodgeball',
                                                                                         'category': 'play_sports'})
         and is_sport({'title': 'Cathedral vs Foley', 'sport': 'Boys Tennis', 'team_ids': ['a', 'b']})
         and is_sport({'title': 'Cathedral Football Playoff vs Foley', 'sport': 'Football', 'team_ids': ['a', 'b']})
         and not is_sport({'title': 'SJU Football: NCAA Second Round', 'category': 'watch_sports', 'team_ids': None})
         and not is_sport({'title': 'Boys Hockey Season Opener', 'category': 'watch_sports'})
         and not is_sport({'title': 'Section 8AA Wrestling', 'category': 'watch_sports'})
         and is_sport({'title': 'Albany Gymnastics Invite', 'category': 'watch_sports'})
         and not any(is_sport({'title': t, 'category': c}) for t, c in
                     [('The Little Mermaid', 'art_theater'), ('HS Fall Band Concert', 'live_music'),
                      ('Knowledge Bowl Meet', None), ('Fresh Skin Tattoos Fundraiser', None)])),
        ('a later drop, or a create in another shape, fails instead of reading an older copy',
         _later_migration_fails('drop function private.event_subject(text, text, text);')
         and _later_migration_fails(subject_sql().replace('$$', '$function$'), changed=True)
         and _later_migration_fails(subject_sql() + '\n' + subject_sql().replace("'hockey'", "'hokey'"), changed=True)),
        *_saves(),
        *_retires(),
        *_downloads(),
    ]
    failed = [name for name, ok in checks if not ok]
    for name in failed:
        print('FAIL:', name)
    print(f'place_photos.py: {len(checks) - len(failed)} passed, {len(failed)} failed')
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    a = sys.argv[1:]
    if '--town' in a:
        i = a.index('--town')
        TOWN = lookup(a[i + 1] if i + 1 < len(a) else '')['photo_slug']
        a = a[:i] + a[i + 2:]
    if a == ['--selftest']:
        selftest()
    elif a[:1] == ['check']:
        # each part ends within 9 minutes, the cloud stops a command at 10; a scene part's 6 minutes ran to 9.6, its slow sites queueing
        check('--logos' in a, minutes=4 if '--scenes' in a else 6, scenes='--scenes' in a)
    elif a == ['live-sheets']:
        live_sheets()
    elif a == ['candidates']:
        candidates(minutes=6)
    elif a[:1] == ['propose'] and len(a) == 3:
        propose(a[1], int(a[2]))
    elif a[:1] == ['takedown'] and len(a) == 3 and a[2].strip():
        takedown(a[1], a[2])
    elif a[:1] == ['retire'] and len(a) == 3 and a[1].isdigit() and a[2].strip():
        n = retire(db(), [a[1]], 'by hand', a[2])
        print(f'row {a[1]} ' + ('taken down' if n else 'was not up (or is not one the Watch key may take down)'))
    elif a == ['sql']:
        print(subject_sql() + '\n\n' + season_sql())
    else:
        sys.exit(__doc__)
