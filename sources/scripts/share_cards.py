#!/usr/bin/env python3
"""
share_cards.py: an Event's link-preview picture, so a texted Event with no photo shows its host's card in Messages,
not the website's yellow "HEY YOU!" (BP app framed-card 08, references/link-preview/).

The picture is the app's Share card face with no photo (framed-card 07): the host's logo cut to its ink on its Search
backdrop, or the host's first letter in a white circle; the title in Font Dubai, the day and time, the BlockParty. name.
Measures are the app's (`ShareMetric`, `SearchLogo.backdrop`, `castShadow`), in points on its 150 pt wide face, scaled
by the picture's width over 150 (its height over 188 when wider). Square, or 1200 x 630 when its logo shows at least
as big in Messages that way (Jesse, 2026-12-17: "square and then do wide only if it fits the image").

`keep`, a step of `morning.py finish`: each approved Event in the next DAYS days whose picture (event_picture) is no
photo and no flyer gets its card, saved once in Storage at places/event-cards/<id>-<hash>.jpg, the hash of what it
shows, and its address in club_events.share_card_url, which blockpartymn.com/e/<id> gives Messages as og:image. A card
whose title, day, logo or letter changed is drawn again under a new name; one already drawn is left alone.

`news`, a step of `morning.py finish` and of the social check: the same for each published News, for
blockpartymn.com/news/<id> (BP app share-sheet 04). Messages cuts a link's picture to a square from its middle, so a News
whose photo or flyer isn't square gets it whole on its own blurred self, and one with no photo its place's logo card; saved
at places/news-cards/, its address in board_items.share_card_url. It runs after the News got its photo.

  python3 sources/scripts/share_cards.py keep --dry-run
  python3 sources/scripts/share_cards.py news --dry-run
  python3 sources/scripts/share_cards.py draw "<title>" "<day line>" <out.jpg> [logo file] [hue]
  python3 sources/scripts/share_cards.py --selftest
"""
import colorsys, hashlib, io, pathlib, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

IOS = pathlib.Path(__file__).resolve().parents[2] / "BlockParty"
DUBAI = IOS / "Resources/Fonts/FontDubai-Black.ttf"
INTER = IOS / "Resources/Fonts/InterTight-SemiBold.ttf"
WORDMARK = IOS / "Assets.xcassets/Wordmark.imageset/Wordmark.png"
INK = (17, 17, 17)
STUDIO_HUE = 34  # Hue.searchStudioHue: a grey logo's, a letter's
FLOOR = (0x46, 0x32, 0x1E)  # Hue.searchFloor


def hsl(h, s, l):
    """Hue.hsl: degrees, percent, percent."""
    r, g, b = colorsys.hls_to_rgb(h / 360, l / 100, s / 100)
    return tuple(round(c * 255) for c in (r, g, b))


def backdrop(w, h, hue, chroma):
    """SearchBackdrop + SearchFloor: a light centred 24% down, radii 130% x 95% of the box, deeper at the edges."""
    s = 30 if chroma else 9
    stops = [hsl(hue, s, 94), hsl(hue, s, 87), hsl(hue, max(5, s - 6), 76)]

    def at(t):  # 0, .5, 1
        t = min(t, 1) * 2
        a, b = (stops[0], stops[1]) if t <= 1 else (stops[1], stops[2])
        f = t if t <= 1 else t - 1
        return [round(x + (y - x) * f) for x, y in zip(a, b)]

    # radial_gradient's value is distance * 255 / 181 (its corner), its edge at 128 px is the ellipse's radius.
    lut = [at(v * 181.02 / 255 / 128) for v in range(256)]
    rx, ry = round(1.3 * w), round(0.95 * h)
    g = Image.radial_gradient("L").resize((2 * rx, 2 * ry), Image.BILINEAR)
    cx, cy = round(0.5 * w), round(0.24 * h)
    g = g.crop((rx - cx, ry - cy, rx - cx + w, ry - cy + h))
    img = Image.merge("RGB", [g.point([c[i] for c in lut]) for i in range(3)])
    # The floor: 0 at 60% down, 5% at 68%, 10% at the foot.
    fade = Image.new("L", (1, h))
    for y in range(h):
        t = y / h
        a = 0 if t < 0.6 else 0.05 * (t - 0.6) / 0.08 if t < 0.68 else 0.05 + 0.05 * (t - 0.68) / 0.32
        fade.putpixel((0, y), round(a * 255))
    img.paste(Image.new("RGB", (w, h), FLOOR), mask=fade.resize((w, h)))
    return img


def inked(logo):
    """The logo cut to its ink: Search's files leave up to a third of each side empty."""
    logo = logo.convert("RGBA")
    box = logo.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    return logo.crop(box) if box else logo


def cast(canvas, logo, x, y, hue, chroma, side):
    """castShadow: three layers of the logo's outline, cast straight down, in a dark shade of its hue."""
    colour = hsl(hue, 30 if chroma else 10, 18)
    alpha = logo.getchannel("A")
    for opacity, blur, drop in ((0.32, max(1.4, side * 0.02) / 2, side * 0.016),
                                (0.20, side * 0.10 / 2, side * 0.055),
                                (0.13, side * 0.26 / 2, side * 0.13)):
        pad = round(blur * 3) + 2
        mask = Image.new("L", (logo.width + 2 * pad, logo.height + 2 * pad))
        mask.paste(alpha.point(lambda a: round(a * opacity)), (pad, pad))
        mask = mask.filter(ImageFilter.GaussianBlur(blur))
        canvas.paste(Image.new("RGB", mask.size, colour), (x - pad, round(y + drop) - pad), mask)
    canvas.paste(logo, (x, y), logo)


def wrap(draw, text, font, width):
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=font) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    return lines + [line] if line else lines


def title_lines(draw, text, size, width):
    """Up to 3 lines, shrinking to 70% before the last line ends in an ellipsis (lineLimit 3, minimumScaleFactor .7)."""
    for scale in (1, 0.95, 0.9, 0.85, 0.8, 0.75, 0.7):
        font = ImageFont.truetype(str(DUBAI), round(size * scale))
        lines = wrap(draw, text, font, width)
        if len(lines) <= 3 and all(draw.textlength(l, font=font) <= width for l in lines):
            return font, lines
    lines = lines[:3]
    while draw.textlength(lines[2] + "…", font=font) > width:
        lines[2] = lines[2].rsplit(" ", 1)[0] if " " in lines[2] else lines[2][:-1]
    lines[2] += "…"
    return font, lines


def draw(title, line, w, h, logo=None, hue=None, letter=None):
    """The picture, w x h. `logo` a PIL image (hue None for a grey one); else `letter`, the host's first letter."""
    # The face's own shape is 150 x 188: a wider picture scales by its height, so the words keep their share of it.
    k = min(w / 150, h / 188)
    chroma = logo is not None and hue is not None
    img = backdrop(w, h, hue if chroma else STUDIO_HUE, chroma)
    d = ImageDraw.Draw(img)
    pad, foot = 12 * k, 11 * k
    inner = w - 2 * pad

    # The words, laid from the foot up: the day and time with the name at its right, the title over them.
    mark = Image.open(WORDMARK).convert("RGBA")
    mh = round(15 * k)
    mark = mark.resize((round(mark.width * mh / mark.height), mh), Image.LANCZOS)
    ink_mark = Image.new("RGBA", mark.size, INK + (255,))
    ink_mark.putalpha(mark.getchannel("A"))
    # Inter Tight, the app's own sans: the cloud that draws the card has no SF.
    sans = ImageFont.truetype(str(INTER), round(12 * k))
    line_w = inner - mark.width - 10 * k
    # Too long for one line: the day, then the time ("Sat, Dec 19" / "1 PM"), not "Sat, Dec 19 · 1" / "PM".
    small = [line] if d.textlength(line, font=sans) <= line_w else (line.split(" · ", 1) if " · " in line
                                                                     else wrap(d, line, sans, line_w)[:2])
    small_h = round(12 * k * 1.2) * len(small)
    foot_h = max(mh, small_h)
    foot_top = h - foot - foot_h
    img.paste(ink_mark, (round(w - pad - mark.width), round(h - foot - mh)), ink_mark)
    for i, text in enumerate(small):
        y = h - foot - small_h + i * round(12 * k * 1.2)
        d.text((pad, y), text, font=sans, fill=INK + (230,), anchor="la")

    font, lines = title_lines(d, title, 21 * k, inner)
    lh = 1.08 * font.size
    title_top = foot_top - 4 * k - lh * len(lines)
    for i, text in enumerate(lines):
        # Font Dubai's line is 1.19 em, ascent .95: set at 1.08, its baseline sits .895 em down each line.
        d.text((pad, title_top + i * lh + 0.895 * font.size), text, font=font, fill=INK, anchor="ls")

    # The mark, centred in the room above the words, 8 pt clear at its top.
    room_top, room_bottom = 8 * k, title_top
    cy = (room_top + room_bottom) / 2
    if logo is not None:
        cut = inked(logo)
        fit = min(w * 0.67 / cut.width, h * 0.33 / cut.height, (room_bottom - room_top) / cut.height)
        cut = cut.resize((round(cut.width * fit), round(cut.height * fit)), Image.LANCZOS)
        x, y = round((w - cut.width) / 2), round(cy - cut.height / 2)
        cast(img, cut, x, y, hue if chroma else STUDIO_HUE, chroma, h * 0.33)
        img.info["mark_box"] = (x, y, x + cut.width, y + cut.height)
    else:
        side = round(w * 0.43)
        x, y = round((w - side) / 2), round(cy - side / 2)
        blur = 7 * k
        shadow = Image.new("L", (side + 6 * round(blur), side + 6 * round(blur)))
        ImageDraw.Draw(shadow).ellipse((3 * round(blur),) * 2 + (3 * round(blur) + side,) * 2, fill=round(0.09 * 255))
        shadow = shadow.filter(ImageFilter.GaussianBlur(blur))
        img.paste(Image.new("RGB", shadow.size, (0, 0, 0)), (x - 3 * round(blur), round(y + 6 * k) - 3 * round(blur)), shadow)
        d.ellipse((x, y, x + side, y + side), fill=(255, 255, 255))
        inter = ImageFont.truetype(str(INTER), round(side * 0.44))
        d.text((x + side / 2, y + side / 2), (letter or "?")[:1].upper(), font=inter, fill=INK, anchor="mm")
        img.info["mark_box"] = (x, y, x + side, y + side)
    img.info["title_box"] = (pad, title_top, w - pad, foot_top)
    img.info["lines"] = lines
    return img


def card(title, line, logo=None, hue=None, letter=None):
    """The preview picture: square, or wide when its logo shows at least as big in Messages that way (Jesse,
    2026-12-17: "square and then do wide only if it fits the image"). Messages shows a square 213 pt wide and a
    1200 x 630 picture 242 pt wide (references/link-preview/SPEC.md)."""
    square = draw(title, line, 1200, 1200, logo=logo, hue=hue, letter=letter)
    if logo is None:
        return square
    wide = draw(title, line, 1200, 630, logo=logo, hue=hue)
    shown = lambda img, pt: (img.info["mark_box"][2] - img.info["mark_box"][0]) * pt / img.width
    return wide if shown(wide, 242) >= shown(square, 213) else square



# --- The morning step ------------------------------------------------------------------------------------------------

DAYS = 60       # Events this far ahead get a card (the mock's count, references/link-preview/SPEC.md)
BUCKET = "places"
FOLDER = "event-cards"


def day_line(e):
    """The card's line, as the app's (FeedWhenLine, not relative): "Thu, Nov 19 · 6:30 PM", or the day alone."""
    d = date.fromisoformat(e["event_date"])
    day = f"{d.strftime('%a')}, {d.strftime('%b')} {d.day}"
    time = (e.get("start_time") or "").strip()
    return day if e.get("all_day") or not time else f"{day} · {time}"


def wants(e, pic):
    """What the Event's card shows, or None when it has a photo or a flyer (Messages shows that)."""
    if pic and pic.get("kind") in ("photo", "flyer") and pic.get("url"):
        return None
    logo = pic.get("url") if pic and pic.get("kind") == "logo" else None
    return {"title": e["title"], "line": day_line(e), "logo": logo, "hue": pic.get("hue") if logo else None,
            "letter": None if logo else (e.get("source_name") or e["title"])}


def name_of(e, want):
    key = "|".join(str(want[k]) for k in ("title", "line", "logo", "hue")) + "|" + (want["letter"] or "")[:1].upper()
    return f"{FOLDER}/{e['id']}-{hashlib.sha1(key.encode()).hexdigest()[:10]}.jpg"


def picture(want, fetch):
    logo = Image.open(io.BytesIO(fetch(want["logo"]))) if want["logo"] else None
    img = card(want["title"], want["line"], logo=logo, hue=want["hue"], letter=want["letter"])
    out = io.BytesIO()
    img.save(out, "JPEG", quality=88)
    return out.getvalue()


def fetch_url(url):
    with urllib.request.urlopen(url, timeout=30) as r:
        return r.read()


def keep(run, dry_run=False, fetch=fetch_url):
    """Draws and saves each card that's missing or out of date; its report line. Anything that breaks is one line."""
    try:
        return kept_lines(run.db, run.today, dry_run, fetch)
    except Exception as e:
        return [f"[share cards] failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(db, today, dry_run, fetch):
    from db import every_row
    rows = every_row(db, "club_events?select=id,title,event_date,start_time,all_day,source_name,share_card_url"
                         f"&kind=eq.event&friends_only=is.false&status=eq.approved&event_date=gte.{today}"
                         f"&event_date=lte.{today + timedelta(days=DAYS)}&order=id")
    with ThreadPoolExecutor(8) as pool:
        pics = list(pool.map(lambda e: db.rest("POST", "rpc/event_picture", {"p_event": e["id"]}), rows))
    todo, logos, made, failed = [], {}, 0, []
    for e, pic in zip(rows, pics):
        want = wants(e, pic)
        if want and not (e.get("share_card_url") or "").endswith("/" + name_of(e, want)):
            todo.append((e, want))
    cached = lambda url: logos[url] if url in logos else logos.setdefault(url, fetch(url))
    for e, want in todo:
        if dry_run:
            continue
        try:
            path = f"{BUCKET}/{name_of(e, want)}"
            try:
                db.storage_put(path, picture(want, cached), "image/jpeg")
            except Exception as err:  # drawn before, its address not saved: the name is the card, so keep it
                if getattr(err, "status", None) not in (400, 409):
                    raise
            db.rest("PATCH", f"club_events?id=eq.{e['id']}",
                    {"share_card_url": f"{db.url}/storage/v1/object/public/{path}"})
            made += 1
        except Exception as err:
            failed.append(f"{e['title']}: {' '.join(str(err).split())[:120]}")
    need = sum(1 for e, p in zip(rows, pics) if wants(e, p))
    line = f"[share cards] {need} Events with no photo, {len(todo)} cards to draw"
    line += " (dry run: nothing written)" if dry_run else f", {made} drawn"
    return [line] + [f"[share cards] failed: {f}" for f in failed[:5]]


# --- A News's square --------------------------------------------------------------------------------------------------

NEWS_FOLDER = "news-cards"
SIDE = 1200


def whole(photo):
    """The whole picture in a square, on its own blurred self: a square is the biggest picture Messages shows whole."""
    photo = photo.convert("RGB")
    ground = ImageOps.fit(photo, (150, 150)).filter(ImageFilter.GaussianBlur(14)).resize((SIDE, SIDE), Image.BICUBIC)
    shown = ImageOps.contain(photo, (SIDE, SIDE), Image.LANCZOS)
    ground.paste(shown, ((SIDE - shown.width) // 2, (SIDE - shown.height) // 2))
    return ground


def news_wants(news, photo, logo):
    """What a News's square shows: its photo, else its place's logo or first letter; None when its photo is square."""
    if photo:
        w, h = photo.get("width") or 0, photo.get("height") or 0
        return None if h and abs(w / h - 1) <= 0.02 else {"photo": photo["url"]}
    logo = logo or {}
    return {"title": news["title"], "line": "News", "logo": logo.get("url"),
            "hue": logo.get("hue") if logo.get("chroma") else None,
            "letter": None if logo.get("url") else (news.get("source_name") or news["title"])}


def news_path(news, want):
    key = "|".join(f"{k}={want[k]}" for k in sorted(want))
    return f"{BUCKET}/{NEWS_FOLDER}/{news['id']}-{hashlib.sha1(key.encode()).hexdigest()[:10]}.jpg"


def news_picture(want, fetch):
    if "photo" not in want:
        return picture(want, fetch)
    out = io.BytesIO()
    whole(Image.open(io.BytesIO(fetch(want["photo"])))).save(out, "JPEG", quality=88)
    return out.getvalue()


def keep_news(db, dry_run=False, fetch=fetch_url):
    """Draws and saves each News's square that's missing or out of date; its report lines, how many still lack one last."""
    try:
        return news_lines(db, dry_run, fetch)
    except Exception as e:
        return [f"[share cards] News failed: {' '.join(str(e).split())[:200]}"]


def news_lines(db, dry_run, fetch):
    from db import every_row
    rows = every_row(db, "board_items?select=id,title,source_name,place_entry_id,share_card_url&status=in.(published,community)&order=id")
    photos = {}  # its first live photo, as blockpartymn.com/news/<id> shows first
    for p in every_row(db, "place_photos?select=news_id,url,width,height,position&news_id=not.is.null&status=eq.live"
                           "&retired_at=is.null&order=news_id,position,id"):
        photos.setdefault(p["news_id"], p)
    logos = {p["entry_id"]: p["search_logo"] for p in every_row(
        db, "places?select=entry_id,search_logo&search_logo=not.is.null&order=entry_id")}
    todo = []
    for n in rows:
        want = news_wants(n, photos.get(n["id"]), logos.get(n["place_entry_id"]))
        url = f"{db.url}/storage/v1/object/public/{news_path(n, want)}" if want else None
        if url != n.get("share_card_url"):
            todo.append((n, want, url))

    def save(job):
        n, want, url = job
        try:
            if want:
                try:
                    db.storage_put(news_path(n, want), news_picture(want, fetch), "image/jpeg")
                except Exception as err:  # drawn before, its address not saved: the name is the card, so keep it
                    if getattr(err, "status", None) not in (400, 409):
                        raise
            db.rest("PATCH", f"board_items?id=eq.{n['id']}", {"share_card_url": url}, prefer="return=minimal")
        except Exception as err:
            return f"{n['title']}: {' '.join(str(err).split())[:120]}"

    failed = []
    if not dry_run:
        with ThreadPoolExecutor(4) as pool:
            failed = [why for why in pool.map(save, todo) if why]
    end = "dry run: nothing written" if dry_run else f"{len(failed)} still without one"
    return [f"[share cards] {len(rows)} News, {len(todo)} squares to draw, {end}"] + \
           [f"[share cards] failed: {f}" for f in failed[:5]]


def selftest():
    checks = []
    ok = lambda good, why: checks.append((bool(good), why))
    logo = Image.new("RGBA", (400, 300))
    ImageDraw.Draw(logo).rectangle((50, 40, 350, 260), fill=(200, 30, 60, 255))
    for w, h in ((1200, 1200), (1200, 630)):
        img = draw("Saint Joseph Lions Club Annual Pancake Breakfast and Silent Auction", "Sat, Dec 19 · 1 PM",
                   w, h, logo=logo, hue=347)
        x0, y0, x1, y1 = img.info["mark_box"]
        ok(img.size == (w, h) and 0 <= x0 < x1 <= w and 0 <= y0 < y1 < img.info["title_box"][1]
           and len(img.info["lines"]) <= 3, f"a {w} x {h} card keeps its logo over its words")
    img = draw("Divine Mercy Chaplet", "Fri, Dec 25 · 6:30 PM", 1200, 1200, letter="Poor Clares")
    ok(img.info["mark_box"][3] < img.info["title_box"][1], "a letter sits over the words")
    long_logo = Image.new("RGBA", (700, 200), (20, 60, 160, 255))  # 3.5:1, as Sauk Rapids-Rice's
    ok(card("Math League Meet", "Mon, Jan 11 · 4 PM", logo=long_logo, hue=66).size == (1200, 630), "a long logo goes wide")
    ok(card("Math League Meet", "Mon, Jan 11 · 4 PM", logo=logo, hue=347).size == (1200, 1200), "a squarer logo stays square")
    ok(card("Divine Mercy Chaplet", "Fri, Dec 25 · 6:30 PM", letter="P").size == (1200, 1200), "a letter is square")

    ok(day_line({"event_date": "2026-12-19", "start_time": " 1 PM"}) == "Sat, Dec 19 · 1 PM", "the day and time")
    ok(day_line({"event_date": "2027-01-05", "start_time": "6 PM", "all_day": True}) == "Tue, Jan 5", "all day: the day alone")
    ev = {"id": "e1", "title": "Chaplet", "event_date": "2026-12-25", "start_time": "6:30 PM", "source_name": "Poor Clares"}
    ok(wants(ev, {"kind": "photo", "url": "u"}) is None and wants(ev, {"kind": "flyer", "url": "u"}) is None,
       "a photo or flyer needs no card")
    ok(wants(ev, None)["letter"] == "Poor Clares" and wants({**ev, "source_name": None}, None)["letter"] == "Chaplet",
       "no picture: the host's letter, else the title's")
    w = wants(ev, {"kind": "logo", "url": "L", "hue": 191})
    ok(w["logo"] == "L" and w["hue"] == 191 and w["letter"] is None, "a logo and its hue")
    ok(name_of(ev, w) != name_of({**ev, "title": "Other"}, wants({**ev, "title": "Other"}, {"kind": "logo", "url": "L"}))
       and name_of(ev, w).startswith("event-cards/e1-"), "a changed card gets a new name")

    png = io.BytesIO()
    logo.save(png, "PNG")
    done = {"e2": f"https://x/storage/v1/object/public/places/{name_of(ev | {'id': 'e2'}, w)}"}

    class Fake:
        url = "https://x"

        def __init__(self):
            self.puts, self.patches = [], []

        def rest(self, method, path, body=None):
            if path.startswith("club_events?select"):
                return [] if "offset=0" not in path else [ev, ev | {"id": "e2", "share_card_url": done["e2"]},
                                                         ev | {"id": "e3"}]
            if path == "rpc/event_picture":
                return {"e3": {"kind": "photo", "url": "p"}}.get(body["p_event"], {"kind": "logo", "url": "L", "hue": 191})
            self.patches.append((path, body))

        def storage_put(self, path, data, content_type):
            self.puts.append((path, data[:3]))

    db = Fake()
    lines = kept_lines(db, date(2026, 12, 18), False, lambda url: png.getvalue())
    ok(lines == ["[share cards] 2 Events with no photo, 1 cards to draw, 1 drawn"], lines)
    ok([p for p, _ in db.puts] == [f"places/{name_of(ev, w)}"] and db.puts[0][1] == b"\xff\xd8\xff",
       "one JPEG saved, the drawn one left alone")
    ok(db.patches == [("club_events?id=eq.e1", {"share_card_url": f"https://x/storage/v1/object/public/places/{name_of(ev, w)}"})],
       "its address saved on the Event")
    dry = Fake()
    ok("dry run" in kept_lines(dry, date(2026, 12, 18), True, None)[0] and not dry.puts and not dry.patches,
       "a dry run writes nothing")

    tall = Image.new("RGB", (800, 1000), (120, 60, 20))
    ImageDraw.Draw(tall).rectangle((0, 0, 800, 40), fill=(255, 255, 255))  # the words at a flyer's top edge
    sq = whole(tall)
    ok(sq.size == (SIDE, SIDE) and min(sq.getpixel((600, 10))) > 240, "a tall flyer is whole in its square, its top edge kept")
    n1 = {"id": "n1", "title": "Seltzer", "source_name": "Bad Habit", "place_entry_id": "bh", "share_card_url": None}
    ok(news_wants(n1, {"url": "u", "width": 1254, "height": 1568}, None) == {"photo": "u"}, "a tall flyer gets a square")
    ok(news_wants(n1, {"url": "u", "width": 1080, "height": 1080}, None) is None, "a square photo needs none")
    ok(news_wants(n1, None, {"url": "L", "hue": 9, "chroma": False})["hue"] is None, "a grey logo has no hue")
    ok(news_wants(n1, None, None)["letter"] == "Bad Habit", "no logo: the place's letter")
    jpg = io.BytesIO()
    tall.save(jpg, "JPEG")

    class News(Fake):
        def rest(self, method, path, body=None, prefer=None):
            first = "offset=0" in path
            if path.startswith("board_items?select"):
                return [n1, n1 | {"id": "n2", "share_card_url": "https://x/old.jpg"}, n1 | {"id": "n3"}] if first else []
            if path.startswith("place_photos"):
                return [{"news_id": "n1", "url": "tall", "width": 800, "height": 1000},
                        {"news_id": "n1", "url": "second", "width": 900, "height": 900},  # its first photo leads
                        {"news_id": "n2", "url": "sq", "width": 900, "height": 900},
                        {"news_id": "n3", "url": "dead", "width": 800, "height": 1000}] if first else []
            if path.startswith("places"):
                return []
            self.patches.append((path, body["share_card_url"]))

    def get(url):
        if url == "dead":
            raise OSError("gone")
        return jpg.getvalue()

    db = News()
    lines = keep_news(db, fetch=get)
    ok(lines[0] == "[share cards] 3 News, 3 squares to draw, 1 still without one" and "gone" in lines[1], lines)
    ok(sorted(db.patches, key=str) == [("board_items?id=eq.n1", f"https://x/storage/v1/object/public/{news_path(n1, {'photo': 'tall'})}"),
                                       ("board_items?id=eq.n2", None)],
       f"the new square's address is saved, a square photo's old one let go: {db.patches}")
    dry = News()
    ok("dry run" in keep_news(dry, True, get)[0] and not dry.puts and not dry.patches, "a dry run writes no square")

    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        selftest()
    elif sys.argv[1:2] == ["draw"] and len(sys.argv) >= 5:
        title, line, out = sys.argv[2:5]
        logo = Image.open(sys.argv[5]) if len(sys.argv) > 5 else None
        hue = int(sys.argv[6]) if len(sys.argv) > 6 else None
        card(title, line, logo=logo, hue=hue, letter=None if logo else title).convert("RGB").save(out, quality=88)
    elif sys.argv[1:2] == ["keep"]:
        sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
        from db import Db
        print("\n".join(kept_lines(Db(), date.today(), "--dry-run" in sys.argv, fetch_url)))
    elif sys.argv[1:2] == ["news"]:
        sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
        from db import Db
        print("\n".join(keep_news(Db(), "--dry-run" in sys.argv)))
    else:
        print(__doc__)
