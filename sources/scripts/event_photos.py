#!/usr/bin/env python3
"""
event_photos.py: every new Event that isn't a game gets a photo of its own (BP app docs/plans/event-photos
09; Jesse, 2026-10-30: "for each event when the event is found or when you bring it to me they should all
have a photo of event. dont worry about games for now"). A step of the morning job and of the social watch
(sources/models/morning.md, social.md):

  python3 sources/scripts/event_photos.py prepare          new Events not yet looked at: their pictures on sheets
  python3 sources/scripts/event_photos.py keep [--dry-run] the helpers' picks saved as each Event's photo
  python3 sources/scripts/event_photos.py dig [--all]      the Events keep left bare, in batches for the finders
                                                           (Sundays or --all: every upcoming Event still bare)
  python3 sources/scripts/event_photos.py dig-sheets       the pages the finders named, read; their pictures on sheets
  python3 sources/scripts/event_photos.py dig-posts        the still-bare titles' places' own posts, read through Apify
  python3 sources/scripts/event_photos.py dig-keep [--dry-run]  the picks saved; every Event the dig finished marked
  python3 sources/scripts/event_photos.py judge            the live picks no judge has seen, in batches for the lookers
                                                           (the photo alone) and the judges
  python3 sources/scripts/event_photos.py judge-second   the matched photos the judge sent down, laid out for a second one
  python3 sources/scripts/event_photos.py judge-keep [--dry-run]  each judge's verdict saved; a photo sent down comes off
  python3 sources/scripts/event_photos.py --selftest

The pictures are the ones each Event came with, so nothing paid starts and no new page is read but its own:
- a Facebook or Instagram post: its own pictures, full size, from the social watch's Apify runs of the last
  LOOKBACK days, read again (reading a finished run is free); with them, up to PLACE_MORE photos from the
  same page's other posts, for an Event whose own post is only a flyer; a post that shares a link to a story
  also offers that story's share picture (og:image), since Facebook hands over only a 139 px preview of it
- a CSB SJU campus listing: its banner picture, one call to the campus calendar for every listing
- any other page: its share picture (og:image), read politely; a page that sets none and names the Event in its
  title is the Event's own page, and gives the photos in it (BP app event-photos 20: Gingerbread Architecture's
  ticket page, 2026-11-15); a list of events gives none, since its photos are other Events'
- with any of these, the cover of the host's Facebook event when the watch found one beside the Event's own listing
  (event_mentions), from the same free runs: the museum's flyer was its Facebook event's cover
Each is downloaded once, at least MIN_WIDTH wide, and drawn numbered on .runs/morning/photos/sheet-N.png; a
helper on the cheap model picks one per Event by sources/models/event-photo.md: a real photo, else the Event's own
flyer from its own post or page (Jesse, 2026-11-02: Pizza night's flyer over the bakery's pastry photo), or none.
`keep` saves each pick the one way every picture is saved (place_photos.save_picture): to the places bucket as a
place_photos row of kind 'event' for that Event ('flyer' for a flyer, which the card shows only when no scene fits)
(one row per Event when one post names several), credited to its place (a post) or its site (a page). It marks
every Event laid out as looked at (club_events.photo_checked_at), found or not, so none is looked at twice. A game
card, a meet or any sport has no photo of its own (place_photos.is_sport, the skill's review page's rule too), and a
sport's card shows the scene pool (event-photos 07); a special game without logos, an opener or a playoff, is looked at
like any Event (event-photos 22).

A News found in a Facebook or Instagram post gets the same look (BP app town-feed 53; Jesse, 2026-11-08: "yes" to News
showing its post's own photo): its own post's pictures only, never its place's other posts, down to NEWS_MIN_WIDTH (a
Newsroom story's own page picture: STORY_MIN_WIDTH), a real photo first, else its own flyer (Jesse, 2026-11-08: "never a flyer" allow). `keep` saves the pick as a place_photos row of kind 'news' tied to the News, and marks every
News laid out as looked at (board_items.photo_checked_at). The helper sees a News's first social.PICTURES; `keep` saves
the pick at position 0 (whole when it is a flyer, so its card drops the headline) and the post's other pictures after it
in the post's order, up to NEWS_PICTURES, for the News page's swipe (BP app town-feed 77).
A News the stories job made shows its post's first picture already: that one stays, the pick and the others go after it,
and a picture it shows is never saved again (event-photos 40).

An Event is looked at again when its host gives it a new cover (writer_wins empties photo_checked_at when its Facebook
event's cover changes) or a post about it is first seen since its last look (BP app watch-every-place 24; Jesse,
2026-11-14: "new images we can use"): the picture it shows now is laid out first as `now showing`, and a better pick
retires it (place_photos.retire; the Watch key takes down only this step's own picks). An Event whose photo a person kept isn't.

Before any of that, a photo a person kept for an Event's title at its place (a publish sheet Jesse said yes to, not this
step's own pick, and a photo, not a flyer) follows to that title's new dates: a show or class listed one day at a time gets its kept photo, not
whatever its listing came with (BP app docs/plans/dig-deeper 20; Reflection and Bréagán, 2026-11-04 to 07). Those
Events are not laid out; `keep` gives each a row of the same picture and marks it looked at.
"""
import argparse, json, re, shutil, sys
from collections import Counter
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote, urlparse

sys.path.insert(0, str(Path(__file__).resolve().parent))
from registry import find_root  # noqa: E402
from where import place_key  # noqa: E402
import social, write_judged  # noqa: E402
from read_events import LOCAL  # noqa: E402
from run import Supabase, deadline, fetch, final_url, late  # noqa: E402
from morning_run import PART_MINUTES, Part  # noqa: E402
from db import DbError  # noqa: E402
from morning import read_items  # noqa: E402
from towns import TOWNS, DEFAULT, lookup  # noqa: E402

LOOKBACK = timedelta(days=8)   # a page on the weekly list is read once a week: the next morning still finds its posts
NEW = timedelta(days=3)        # an Event found longer ago than this was there before this step
WEEKLY_DAY = 6                 # Sunday, Chicago time: the dig's weekly pass, before the week's Events (Jesse, 2026-11-10)
WEEKLY_AHEAD = timedelta(days=28)  # the weekly pass reaches Events this close; hosts post nearer the day
PLACE_MORE = 6                 # the same page's other photos offered beside a post's own pictures
MIN_WIDTH = 1000               # as scenes.py: the card is width-bound and asks for 1200 px
# A flyer from SMALLEST to MIN_WIDTH runs sharpened (sharpen.py; Jesse, 2026-11-13, Apollo's 379 px SpongeBob poster:
# "add it to automating events"); a photo that small never runs, and one under SMALLEST has too little to sharpen.
SMALLEST = 360
SMALL_MOST = 2                 # small pictures laid out for one Event, beside (not counted in) a step's `most`
# A News's own picture: Jesse took JoeTown's 720 px group shot of its new merch over the post's sharp portrait
# ("the other ones get attention of users more", 2026-11-08, town-feed 53).
NEWS_MIN_WIDTH = 720
# A Newsroom story's own picture: KNSI's site has none wider than 630 px and The Record's Girl Scouts was 571, so every
# KNSI story was a card with no picture (BP app news 07; Jesse, 2026-12-31: "Why do we not have photos with news cards?
# Especially if they come with them").
STORY_MIN_WIDTH = 560
NEWS_PICTURES = 10             # a News keeps every picture of its post, up to Instagram's carousel's 10 (town-feed 77)
PER_SHEET = 4                  # Events on one sheet, so a helper sees each picture big enough
TILE = 300
TOWN = TOWNS[DEFAULT]["photo_slug"]  # the photo store's folder and place_photos.town; --town sets it
CAMPUS_API = "https://my.csbsju.edu/api/v2/events/unauthenticated/"
CAMPUS_PAGE = re.compile(r"my\.csbsju\.edu/public/events/(\d+)")
POST = re.compile(r"(?:facebook|instagram)\.com/")
OWN = "event photos"           # place_photos.proposed_by on this step's own picks; any other live row a person kept
FOLLOW = "its title's kept photo"  # proposed_by on a copy: only the row a person kept follows, so taking it down ends it
FOLLOWED = ("town", "url", "source_url", "kind", "width", "height", "credit", "description", "whole")


def out_dir():
    return find_root() / ".runs" / "morning"


def todo(db, now):
    """Approved Events found in the last NEW, still to come, never looked at, that take a photo (place_photos.no_photo)."""
    today, since = now.astimezone(LOCAL).date(), (now - NEW).isoformat()
    rows = db.rest("GET", "club_events?select=id,title,event_date,location,description,category,sport,team_ids,"
                          "source_name,source_url,place_entry_id"
                          f"&status=eq.approved&kind=eq.event&friends_only=is.false&photo_checked_at=is.null&created_at=gte.{quote(since)}"
                          f"&or={quote(f'(event_date.gte.{today},end_at.gte.{today})')}&order=created_at&limit=300")
    import place_photos
    return [r for r in rows if not place_photos.no_photo(r)]


def todo_again(db, now, skip=()):
    """Upcoming Events to look at again (BP app watch-every-place 24; Jesse, 2026-11-14: "new images we can use"): a
    host's new cover on its Facebook event (writer_wins empties photo_checked_at when source_words' cover changes), or
    a post or Facebook event about it first seen since it was looked at, laid out with that post's pictures or that
    event's cover (BP app event-photos 20). The Event's own listing seen again is not new. Not `skip` (this step's new
    Events) or one that takes no photo (place_photos.no_photo)."""
    import place_photos
    today, since = now.astimezone(LOCAL).date(), (now - NEW).isoformat()
    cols = ("id,title,event_date,location,description,category,sport,team_ids,source_name,source_url,place_entry_id,"
            "photo_checked_at")
    again = {e["id"]: e for e in db.rest("GET", f"club_events?select={cols}&status=eq.approved&kind=eq.event"
                                                f"&photo_checked_at=is.null&source_words=not.is.null"
                                                f"&created_at=lt.{quote(since)}&event_date=gte.{today}")}
    seen = db.rest("GET", f"event_mentions?select=source_name,source_url,first_seen,club_events!inner({cols})"
                          f"&first_seen=gte.{quote(since)}&source_url=match.{quote('(facebook|instagram)[.]com/')}"
                          f"&club_events.status=eq.approved&club_events.kind=eq.event&club_events.event_date=gte.{today}")
    # A post goes before a Facebook event: its pictures are laid out, and the event's cover comes with any look (candidates).
    for m in sorted(seen, key=lambda m: "/events/" in m["source_url"]):
        e = m.get("club_events") or {}
        if (not e.get("id") or e["id"] in again or not post_key(m["source_url"])
                or post_key(m["source_url"]) == post_key(e.get("source_url"))):
            continue
        looked = e.get("photo_checked_at")
        if not looked or when(m["first_seen"]) > when(looked):  # credited to whoever posted it
            again[e["id"]] = {**e, "source_url": m["source_url"], "source_name": m["source_name"]}
    return [e for i, e in again.items() if i not in skip and not place_photos.no_photo(e)]


def when(stamp):
    return datetime.fromisoformat(str(stamp).replace("Z", "+00:00"))


def also_listed(db, events):
    """{Event id: [[a Facebook event of it, whose event it is]]}: the ones the watch found beside the Event's own
    listing (event_mentions). Its cover is this Event's too (BP app event-photos 20)."""
    ids, out = sorted({e["id"] for e in events}), {}
    for i in range(0, len(ids), 100):
        for m in db.rest("GET", "event_mentions?select=event_id,source_name,source_url"
                                f"&event_id=in.({','.join(ids[i:i + 100])})&source_url=match.{quote('facebook[.]com/events/')}"):
            out.setdefault(m["event_id"], []).append([m["source_url"], m.get("source_name") or ""])
    return out


def showing(db, events):
    """(the Events whose photo nobody kept by hand, {Event id: the live rows this step picked for it}). A person's
    photo, or one following its title from a person's, stays: that Event isn't laid out. This step's own pick is laid
    out first as `now showing`, so the picker keeps it unless a new picture beats it."""
    ids = sorted({e["id"] for e in events})
    if not ids:
        return events, {}
    mine, theirs = {}, set()
    for i in range(0, len(ids), 100):
        for r in db.rest("GET", f"place_photos?select=id,event_id,kind,url,proposed_by&status=eq.live"
                                f"&event_id=in.({','.join(ids[i:i + 100])})"):
            if r.get("proposed_by") == OWN:
                mine.setdefault(r["event_id"], []).append(r)
            else:
                theirs.add(r["event_id"])
    return [e for e in events if e["id"] not in theirs], mine


def todo_news(db, now):
    """News never looked at, found within LOOKBACK: published ones found in a Facebook or Instagram post (the runs that
    can still be read again for free, town-feed 53), and a Newsroom's from its own story page, whose share picture is
    the one its link shows in Messages (BP app area-news 03), one on Community alone (friends 34) too. An Area news
    waiting for its level (staging, with its town) is looked at the morning it is found, so its picture is ready the day
    it shows; looked at once, shown or not."""
    since, cols = (now - LOOKBACK).isoformat(), "id,title,blurb,source_name,source_url,place_entry_id"
    posts = db.rest("GET", f"board_items?select={cols}"
                           f"&status=eq.published&photo_checked_at=is.null&created_at=gte.{quote(since)}"
                           f"&source_url=match.{quote('(facebook|instagram)[.]com/')}&order=created_at&limit=300")
    pages = db.rest("GET", f"board_items?select={cols}&newsroom=is.true&source_url=like.http*"
                           f"&or=(status.in.(published,community),and(status.eq.staging,town.not.is.null))"
                           f"&photo_checked_at=is.null&created_at=gte.{quote(since)}&order=created_at&limit=300")
    # A News whose link is a site's home page (Stearns County's) has the site's share picture, never the story's.
    seen = {n["id"] for n in posts}
    return posts + [n for n in pages if n["id"] not in seen and not POST.search(n["source_url"])
                    and urlparse(n["source_url"]).path.strip("/")]


def news_groups(news):
    """One block per News, keyed n1, n2… beside the Events' e1, e2…"""
    return [{"source_url": n["source_url"], "title": n["title"], "news": n, "events": [], "key": f"n{i}"}
            for i, n in enumerate(news, 1)]


def in_list(values):
    """A PostgREST in.() filter's value, each quoted, so commas, quotes and brackets in a title stay inside it."""
    return quote("(" + ",".join('"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"' for v in sorted(values)) + ")")


def kept_photos(db, events):
    """{Event id: the live photo a person kept for another Event of its title at its place}, the newest one when there
    are several. Only a photo follows: a flyer's words name one date, and nothing reads them here. This step's own
    picks don't follow (their Event's listing picked them), nor do earlier copies (so a photo taken down stops
    following), nor to an Event with no place. Both reads are bounded by the morning's places, not by a title's
    history: a weekly Event adds a date every week."""
    keys = {(e["title"], e["place_entry_id"]) for e in events if e.get("place_entry_id")}
    if not keys:
        return {}
    places = in_list({p for _, p in keys})
    same = {o["id"]: (o["title"], o["place_entry_id"])
            for o in db.rest("GET", f"club_events?select=id,title,place_entry_id&title=in.{in_list({t for t, _ in keys})}"
                                    f"&place_entry_id=in.{places}")
            if (o["title"], o["place_entry_id"]) in keys}
    if not same:
        return {}
    best = {}
    for r in db.rest("GET", f"place_photos?select=id,event_id,proposed_by,{','.join(FOLLOWED)}&status=eq.live&kind=eq.event"
                            f"&entry_id=in.{places}&event_id=not.is.null&order=id.desc"):
        k = same.get(r["event_id"])
        if k and r.get("proposed_by") not in (OWN, FOLLOW) and (k not in best or r["id"] > best[k]["id"]):
            best[k] = r
    return {e["id"]: best[(e["title"], e.get("place_entry_id"))] for e in events if (e["title"], e.get("place_entry_id")) in best}


def post_key(url):
    """One post however its address is written: a Facebook post's id, an Instagram code, an Event's number."""
    m = re.search(r"pfbid\w+|/posts/(\d+)|/p/([\w-]+)|/reel/([\w-]+)|/events/(\d+)", url or "")
    return next((g for g in m.groups() if g), m.group(0)) if m else None


def full_size(url):
    """A Facebook picture as uploaded: its address names the 590 px copy (ctp=s590x590) beside the original's
    size (cstp=mx1536x2048), and asks for the original without it (Oct 30: 443 px became 1536)."""
    return re.sub(r"[?&]ctp=[^&]*", "", url) if "fbcdn" in url else url


def owner(row):
    """Whose post a row is. A Facebook event names only its hosts: the first one's page, as a post names it."""
    host = next(iter(row.get("organizators") or []), None) or {}
    return (row.get("ownerUsername") or row.get("pageName") or (row.get("user") or {}).get("name")
            or row.get("facebookUrl") or (host.get("url") or "").rstrip("/").rsplit("/", 1)[-1]).lower()


def kind_of(row):
    return "instagram" if row.get("_task", "").endswith("instagram") or row.get("shortCode") else "facebook"


def pictures(row, most=social.PICTURES):
    """A row's pictures as [{url, about}]: a post's (social.picture_urls, full size, at most `most`), an Events tab's
    cover."""
    if row.get("imageUrl") and not row.get("media"):
        return [{"url": row["imageUrl"], "about": row.get("imageCaption") or ""}]
    return [{**p, "url": full_size(p["url"])} for p in social.picture_urls(kind_of(row), row, most)]


def social_rows(now):
    """Every post and Events-tab row of the social watch's runs that finished within LOOKBACK, newest first."""
    tasks = {n: t for n, t in social.by_name("/actor-tasks").items() if re.match(r"bp-(busy|weekly)-", n)}
    rows = []
    for name, t in sorted(tasks.items()):
        runs = social.api("GET", f"/actor-tasks/{t['id']}/runs?desc=true&limit=40")["data"]["items"]
        for r in runs:
            done = r.get("finishedAt") and datetime.fromisoformat(r["finishedAt"].replace("Z", "+00:00"))
            if done and now - done < LOOKBACK and r.get("status") == "SUCCEEDED":
                rows += [{"_task": name, "_at": r["finishedAt"], **x} for x in social.items(r["defaultDatasetId"])
                         if not x.get("error")]
    return sorted(rows, key=posted, reverse=True)


def posted(row):
    """When a row was posted, as text that sorts: Facebook gives seconds, Instagram an ISO time."""
    t = row.get("timestamp") or row.get("time") or row.get("_at") or ""
    return datetime.fromtimestamp(t, timezone.utc).isoformat() if isinstance(t, (int, float)) else str(t)


def said(row):
    """A post's own words, which the picker reads as the picture's caption (BP app dig-deeper 25)."""
    return " ".join(str(row.get("text") or row.get("caption") or "").split())[:200]


def from_posts(group, rows, share=None, more=PLACE_MORE, most=social.PICTURES):
    """A post's own pictures, then its page's other photos: [{url, about, from, page}]. An Event a post links
    to (facebook.com/events/<n>) takes that post's pictures, or the Events tab's cover. A post that shares a
    link to a story (CSB's post on Emily Sheehan's show, 2026-11-03) comes with Facebook's 139 px preview only:
    the story's own share picture goes first. A link that names no post (a page, a video) has none: every row
    without a post id would match it, whoever posted it. The same holds for a row that names no owner: it has no
    page whose other photos could be offered."""
    key = post_key(group["source_url"])
    if not key:
        return []
    own = [r for r in rows if post_key(r.get("url") or r.get("topLevelUrl")) == key]
    if not own and "/events/" in group["source_url"]:
        own = [r for r in rows if key in json.dumps(r.get("text") or r.get("caption") or "")
               or key in json.dumps(r.get("textReferences") or [])]
    if not own:
        return []
    page = own[0].get("url") or group["source_url"]
    link = own[0].get("link") or ""
    story = (share or share_picture)(link) if link.startswith("http") and not POST.search(link) else None
    out = ([{"url": story, "about": "", "from": "page", "page": link}] if story else []) \
        + [{**p, "from": "post", "page": page, "posted": posted(own[0])[:10], "words": said(own[0])} for p in pictures(own[0], most)]
    mine = len(out)
    seen = {post_key(r.get("url")) for r in own}
    for r in rows:
        if len(out) >= mine + more:
            break
        if owner(own[0]) and owner(r) == owner(own[0]) and post_key(r.get("url")) not in seen:
            seen.add(post_key(r.get("url")))
            out += [{**p, "from": "other post", "page": r.get("url") or page, "posted": posted(r)[:10], "words": said(r)}
                    for p in pictures(r)[:2]]
    return out[:mine + more]


def campus_banners(groups, get=fetch):
    """{listing id: banner picture} for the campus listings among the groups, in one call."""
    ids = {m.group(1) for g in groups for m in [CAMPUS_PAGE.search(g["source_url"] or "")] if m}
    if not ids:
        return {}
    days = sorted(e["event_date"] for g in groups for e in g["events"] if CAMPUS_PAGE.search(g["source_url"] or ""))
    after = datetime.combine(date.fromisoformat(days[0]), datetime.min.time(), LOCAL).astimezone(timezone.utc)
    before = datetime.combine(date.fromisoformat(days[-1]) + timedelta(days=1), datetime.min.time(), LOCAL).astimezone(timezone.utc)
    _, raw = get(f"{CAMPUS_API}?in_range_after={after:%Y-%m-%dT%H:%M:%SZ}&in_range_before={before:%Y-%m-%dT%H:%M:%SZ}"
                 "&field=id&field=effective_banner_picture_url&paginate=false&published=true")
    rows = json.loads(raw)
    rows = rows.get("results", rows) if isinstance(rows, dict) else rows
    return {str(r["id"]): r["effective_banner_picture_url"] for r in rows
            if str(r.get("id")) in ids and r.get("effective_banner_picture_url")}


story_words = {}  # a page -> (its own title, its own description), kept by share_picture from its one read of the
                  # page, as run.final_url keeps where a page landed (BP app area-news 08)


def share_picture(url, get=fetch):
    """A page's share picture (og:image), read politely; None when it has none or won't answer. The same read keeps
    the page's own title and description (og:title, og:description) in story_words."""
    import place_photos
    try:
        _, raw = get(url)
    except Exception:
        return None
    tags = list(place_photos.metas(raw))
    first = lambda key: " ".join(next((v for k, v in tags if k == key), "").split())
    story_words[url] = (first("og:title")[:120], first("og:description")[:240])
    return next((v for k, v in tags if k in place_photos.SHARE_KEYS), None)


def file_name(url):
    """A picture's file name as its site named it, the query string cut off: often what the picture shows (WJON's
    attachment-2026-vs-concordia-8-2.jpg, attachment-water-tower.jpg); "" when the address ends in a folder."""
    return urlparse(url).path.rsplit("/", 1)[-1][:80]


def groups_of(events, by=lambda e: e.get("source_url") or ""):
    """One block per post or page and title: three dates of one yoga class share their post's pictures. The dig's
    `by` is the place: a show listed one page a date is dug once."""
    out = {}
    for e in events:
        out.setdefault((by(e), e["title"]), {"source_url": e.get("source_url") or "",
                                             "title": e["title"], "events": []})["events"].append(e)
    return list(out.values())


def own_page_photos(group, read=None, pages=None):
    """The photos in an Event's own page, for a page that sets no share picture: [{url, about, from, page}]. Own means
    the page's title names the Event, or it is a News's own story; a list of events doesn't, and its photos are other Events'. `pages` keeps each
    page's read, so a list of twenty Events is read once."""
    src, pages = group["source_url"], {} if pages is None else pages
    if src not in pages:
        try:
            pages[src] = (read or page_pictures)(src)
        except Exception:
            pages[src] = ([], "")
    pics, title = pages[src]
    words = lambda s: " ".join(re.findall(r"[a-z0-9]+", (s or "").lower()))
    # A Newsroom's News links its own story, and its title is our short one, not the page's (area-news 03).
    if not group.get("news") and (not words(group["title"]) or words(group["title"]) not in words(title)):
        return []
    return [{"url": u, "about": alt, "from": "page", "page": group["source_url"]} for u, alt in pics[:PER_PAGE]]


def candidates(groups, rows, banners, share=share_picture, read=None):
    import place_photos
    pages = {}
    for g in groups:
        src = g["source_url"]
        if POST.search(src):
            # A News takes only its own post's pictures (Jesse, 2026-11-08), every one of them (town-feed 77).
            g["cands"] = (from_posts(g, rows, share, more=0, most=NEWS_PICTURES) if g.get("news")
                          else from_posts(g, rows, share))
        elif CAMPUS_PAGE.search(src):
            pic = banners.get(CAMPUS_PAGE.search(src).group(1))
            g["cands"] = [{"url": pic, "about": "", "from": "listing", "page": src}] if pic else []
        elif src.startswith("http"):
            pic = share(src)
            # Its full size first when the share picture is a site builder's small copy (The Record's 600 px,
            # area-news 03); download keeps the wider of the two.
            g["cands"] = ([{"url": u, "about": "", "from": "page", "page": src}
                           for u in dict.fromkeys((place_photos.full_size(pic), pic))] if pic
                          else own_page_photos(g, read, pages))
            if g.get("news"):  # the story page's own words, for the picker; its <title> when it sets no og:title (KVSC)
                title, says = story_words.get(src, ("", ""))
                g["page_title"], g["page_says"] = title or pages.get(src, ([], ""))[1], says
        else:
            g["cands"] = []
        had = {post_key(src)}
        for url, by in g.get("also") or ():  # its host's Facebook event, found beside this listing: the cover, once
            if post_key(url) not in had:
                had.add(post_key(url))
                g["cands"] += [{**c, "by": by} for c in from_posts({"source_url": url}, rows, share, more=0)]
    return groups


def download(groups, folder, grab=None, n=0, most=None):
    """Each candidate to folder/c<n>.jpg, numbered after `n`; one under MIN_WIDTH (but SMALL_MOST small ones), a repeat
    of another (the wider stays), or one that won't download is dropped, and none after a group's `most` full-size
    ones. Returns the failures as lines."""
    import place_photos
    from PIL import Image
    grab = grab or (lambda c, dest: social.fetch_picture(c["url"], dest, place_photos.LONG_SIDE) if POST.search(c["page"])
                    else place_photos.download(c["url"], dest))
    folder.mkdir(parents=True, exist_ok=True)
    failed = []
    for g in groups:
        kept, hashes = [], []
        for c in g["cands"]:
            if most and sum(1 for k in kept if not k.get("small")) >= most:
                break
            n += 1
            dest = folder / f"c{n}.{'jpg' if POST.search(c['page']) else 'png'}"  # a page's may be see-through
            try:
                w, h = grab(c, dest)
            except Exception as e:
                failed.append(f"{g['title']}: c{n} would not download ({str(e)[:80]})")
                continue
            small = not g.get("news") and SMALLEST <= w < MIN_WIDTH
            floor = MIN_WIDTH if not g.get("news") else NEWS_MIN_WIDTH if POST.search(c["page"]) else STORY_MIN_WIDTH
            if w < floor and not small:
                continue
            hsh = place_photos.dhash(Image.open(dest))
            this = {**c, "n": n, "file": str(dest), "w": w, "h": h, **({"small": True} if small else {})}
            twin = next((i for i, x in enumerate(hashes) if place_photos.same_picture(hsh, x)), None)
            if twin is not None:  # a share picture's small copy first, its original after: the original stays
                if w > kept[twin]["w"]:
                    kept[twin] = this
                continue
            if small and sum(1 for k in kept if k.get("small")) >= SMALL_MOST:
                continue
            hashes.append(hsh)
            kept.append(this)
        g["cands"] = kept
    return failed


def sheets(groups, folder):
    """One sheet per PER_SHEET groups with pictures: each Event's block, its pictures numbered, and a batch file
    naming the sheet and every picture's source for the helper."""
    import place_photos
    from PIL import Image, ImageDraw
    shown = [g for g in groups if g["cands"]]
    # A News's helper sees its post's first social.PICTURES, as the morning judge does (its cost); keep saves the rest
    # after its pick (town-feed 77).
    laid = lambda g: g["cands"][:social.PICTURES] if g.get("news") else g["cands"]
    for i in range(0, len(shown), PER_SHEET):
        part, k = shown[i:i + PER_SHEET], i // PER_SHEET + 1
        cols = max(len(laid(g)) for g in part)
        sheet = Image.new("RGB", (cols * TILE + 20, len(part) * (TILE + 80) + 10), "white")
        d, big, small = ImageDraw.Draw(sheet), place_photos.font(22), place_photos.font(16)
        lines = [f"Sheet: {folder / f'sheet-{k}.png'}", ""]
        for row, g in enumerate(part):
            y, e = row * (TILE + 80) + 10, g.get("news") or g["events"][0]
            if g.get("news"):
                head = f"{g['key']}  News: {g['title']} · {e.get('source_name') or ''}"
                about = {"news": True, "host": e.get("source_name") or "", "about": " ".join((e.get("blurb") or "").split())[:240],
                         **{k: g[k] for k in ("page_title", "page_says") if g.get(k)}}
            else:
                head = f"{g['key']}  {g['title']} · {e['event_date']} · {e.get('location') or e.get('source_name') or ''}"
                about = {"host": e.get("source_name") or "", "place": e.get("location") or "", "date": e["event_date"],
                         "about": " ".join((e.get("description") or "").split())[:240],
                         **({"exhibit": True} if is_exhibit(e) else {})}
            place_photos.label(d, (10, y), head, big, cols * TILE)
            story = bool(g.get("news")) and not POST.search(g["source_url"])  # a Newsroom's own story page
            lines.append(json.dumps({"event": g["key"], "title": g["title"], **about,
                                     "pictures": [{"pick": f"c{c['n']}", "from": c["from"], "meta_says": c["about"][:160],
                                                   **({"file_name": file_name(c["url"])} if story and file_name(c["url"]) else {}),
                                                   **({"page": c["page"], "page_title": c["title"], "finder_says": c["why"]}
                                                      if "title" in c else {}),
                                                   **({"posted": c["posted"]} if c.get("posted") else {}),
                                                   **({"small": True} if c.get("small") else {}),
                                                   **({"words": c["words"]} if c.get("words") else {})}
                                                  for c in laid(g)]}, ensure_ascii=False))
            for col, c in enumerate(laid(g)):
                im = Image.open(c["file"])
                im.thumbnail((TILE - 10, TILE - 10))
                x = col * TILE + 10
                sheet.paste(im, (x, y + 32))
                place_photos.label(d, (x, y + TILE + 26), f"c{c['n']} · {c['from']} · {c['w']}×{c['h']}", small, TILE - 12)
        sheet.save(folder / f"sheet-{k}.png")
        (folder / f"batch-{k}.txt").write_text("\n".join(lines) + "\n")
    return (len(shown) + PER_SHEET - 1) // PER_SHEET


def prepare(out, now=None, db=None, rows=None, banners=None, share=share_picture, grab=None, read=None):
    now = now or datetime.now(timezone.utc)
    folder = out / "photos"
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    db = db or Supabase()
    events = todo(db, now)
    try:
        kept = kept_photos(db, events)
    except DbError as x:  # following is a shortcut: without it every Event is laid out as before
        print(f"[photos] kept photos not read, every new Event laid out: {x}")
        kept = {}
    follow =[{"event": e, "row": kept[e["id"]]} for e in events if e["id"] in kept]
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "follow.json").write_text(json.dumps(follow, indent=1, ensure_ascii=False))
    if follow:
        print(f"[photos] {len(follow)} new Events take the photo kept for their title: "
              + "; ".join(sorted({f['event']['title'] for f in follow})))
    events = [e for e in events if e["id"] not in kept]
    try:
        events += todo_again(db, now, {e["id"] for e in events} | set(kept))
        events, own = showing(db, events)
    except DbError as x:  # a second look is an addition: without it every new Event is still laid out
        print(f"[photos] Events to look at again not read, new Events only: {x}")
        own = {}
    try:
        also = also_listed(db, events)
    except DbError as x:  # an addition too: without it each Event is laid out from its own listing
        print(f"[photos] Facebook events beside a listing not read: {x}")
        also = {}
    groups = groups_of(events)
    for i, g in enumerate(groups, 1):
        g["key"] = f"e{i}"
        g["also"] = sorted({(u, by) for e in g["events"] for u, by in also.get(e["id"], [])})
    try:
        news = news_groups(todo_news(db, now))
    except DbError as x:  # the News are an addition: without them every Event is still laid out
        print(f"[photos] new News not read, Events only: {x}")
        news = []
    groups += news
    if rows is None:
        rows = social_rows(now) if any(POST.search(g["source_url"]) or g.get("also") for g in groups) else []
    candidates(groups, rows, campus_banners(groups) if banners is None else banners, share, read)
    for g in groups:  # what an Event shows now goes first; a better pick retires it (keep)
        now_rows = [r for e in g["events"] for r in own.get(e["id"], [])]
        if now_rows:
            g["retire"] = [{"id": r["id"], "kind": r["kind"]} for r in now_rows]
            shown = next((r for r in now_rows if r["kind"] == "event"), now_rows[0])
            g["cands"] = [{"url": shown["url"], "about": "", "from": "now showing", "page": shown["url"]}] + g["cands"]
    failed = download(groups, folder, grab)
    n = sheets(groups, folder)
    (folder / "events.json").write_text(json.dumps(groups, indent=1, ensure_ascii=False))
    with_pics = sum(1 for g in groups if g["cands"] and not g.get("news"))
    news_pics = sum(1 for g in news if g["cands"])
    print(f"[photos] {len(events)} Events to look at ({len(groups) - len(news)} posts or pages, "
          f"{sum(1 for g in groups if g.get('retire'))} beside the photo they show now): {with_pics} with pictures, "
          f"{len(groups) - len(news) - with_pics} with none; {len(news)} new News from posts or story pages, {news_pics} with pictures; "
          f"{n} sheets ({folder})")
    for ln in failed:
        print(f"[photos]   {ln}")
    return groups


def plan(lines, groups):
    """The helpers' lines as picks: {group key: (candidate, what it shows, a flyer?)}, only a group laid out and one
    of its own pictures, each group once. A flyer from another post of the place counts too, when its words still
    hold for the Event (`sources/models/event-photo.md`, Jesse, 2026-11-05). A News takes its own post's flyer too
    (Jesse, 2026-11-08). A small picture runs only as a flyer, sharpened (SMALLEST)."""
    by, picks = {g["key"]: g for g in groups}, {}
    for ln in lines:
        if not isinstance(ln, dict) or ln.get("event") not in by or ln["event"] in picks:
            continue
        c = next((c for c in by[ln["event"]]["cands"] if f"c{c['n']}" == str(ln.get("pick") or "").strip()), None)
        if c and (ln.get("flyer") or not c.get("small")):
            picks[ln["event"]] = (c, " ".join(str(ln.get("shows") or "").split())[:80] or None, bool(ln.get("flyer")))
    return picks


def pieces_of(lines, groups):
    """An exhibit's other pieces of its show, after its pick, as the picker named them (`"pieces"`, dig.md): {group key:
    [candidate]}, each one of the group's own pictures once, none small, none its pick, at most PIECES with the pick
    (BP app event-photos 25). Only an exhibit's; only a group whose pick is a photo, never a flyer."""
    picks, by, out = plan(lines, groups), {g["key"]: g for g in groups}, {}
    for ln in lines:
        if not isinstance(ln, dict) or ln.get("event") not in picks or ln["event"] in out:
            continue
        g, (pick, _, flyer) = by[ln["event"]], picks[ln["event"]]
        if not g.get("exhibit") or flyer:
            continue
        cands = {f"c{c['n']}": c for c in g["cands"]}
        chosen, seen = [], {pick["url"]}
        for name in ln.get("pieces") or ():
            c = cands.get(str(name).strip())
            if c and not c.get("small") and c["url"] not in seen and len(chosen) < PIECES - 1:
                seen.add(c["url"])
                chosen.append(c)
        if chosen:
            out[ln["event"]] = chosen
    return out


def image_of(c, clear=None):
    """A pick's picture as it runs: a small flyer sharpened (sharpen.py). None when it can't be sharpened here (no
    numpy or onnxruntime, or the model failed): its Event isn't marked, so a run with the morning's libraries lays it
    out again."""
    from PIL import Image
    im = Image.open(c["file"])
    if not c.get("small"):
        return im
    import sharpen
    try:
        return (clear or sharpen.sharpen)(im)
    except Exception as e:  # one flyer the model chokes on never stops the Events after it
        print(f"[photos]   c{c.get('n')} not sharpened: {type(e).__name__}: {str(e)[:120]}")
        return None


def entry_of(e):
    """Where an Event's photo is filed: its place, else its host's registry entry."""
    if e.get("place_entry_id"):
        return e["place_entry_id"]
    ids = write_judged.names().get(place_key(e.get("source_name") or ""), [])
    return ids[0] if ids else "unplaced"


def picture_hash(url, dest, grab):
    """The fingerprint of a picture at an address, downloaded to dest."""
    import place_photos
    from PIL import Image
    grab(url, dest)
    return place_photos.dhash(Image.open(dest))


def keep(out, dry_run=False, db=None, now=None, grab=None):
    import place_photos
    from PIL import Image
    grab = grab or place_photos.download
    folder = out / "photos"
    groups = json.loads((folder / "events.json").read_text()) if (folder / "events.json").exists() else []
    picks = plan(read_items(out / "event_photos.jsonl"), groups)
    follow = json.loads((folder / "follow.json").read_text()) if (folder / "follow.json").exists() else []
    db = db or (None if dry_run else Supabase())
    stamp = (now or datetime.now(timezone.utc)).isoformat()
    by_key = {g["key"]: g for g in groups}
    followed = {f["event"]["id"]: f for f in follow}
    group_of, unsaved = {e["id"]: g["key"] for g in groups for e in g["events"]}, set()

    def save_one(key):
        kind, what = key.split(":", 1)
        if kind == "looked" and group_of.get(what) in unsaved:
            return
        if kind == "looked":
            return db.rest("PATCH", f"club_events?id=eq.{what}", {"photo_checked_at": stamp}, prefer="return=minimal")
        if kind == "seen":
            return db.rest("PATCH", f"board_items?id=eq.{what}", {"photo_checked_at": stamp}, prefer="return=minimal")
        try:
            if kind == "follow":
                e, r = followed[what]["event"], followed[what]["row"]
                return db.rest("POST", "place_photos", [{**{k: r[k] for k in FOLLOWED if r.get(k) is not None},
                                                         "entry_id": e["place_entry_id"], "event_id": e["id"], "status": "live",
                                                         "proposed_by": FOLLOW}],
                               "return=minimal")
            g, (c, shows, flyer) = by_key[what], picks[what]
            if g.get("news"):
                # The pick leads at 0, marked whole when it is the post's own graphic (its card then drops the
                # headline); the post's other pictures follow in the post's order, each saved on its own, so one
                # an earlier run saved skips only itself (town-feed 77).
                n = g["news"]
                rest = [o for o in g["cands"] if o["from"] == "post" and o["n"] != c["n"]][:NEWS_PICTURES - 1]
                # One the stories job made shows its post's first picture already (event-photos 40): that one stays the
                # cover and is not saved again, and the pick and the others go after it.
                live = db.rest("GET", f"place_photos?select=url,position&status=eq.live&kind=eq.news&news_id=eq.{n['id']}") or []
                try:
                    has = [picture_hash(r["url"], folder / f"live-{what}-{i}.png", grab) for i, r in enumerate(live)]
                except Exception as x:  # it has its cover: no more pictures is better than the same one twice
                    return print(f"[photos]   {g['title']}: the picture it shows can't be read, no more added ({str(x)[:80]})")
                first = max((r["position"] for r in live), default=-1) + 1
                new = [o for o in [c] + rest
                       if not any(place_photos.same_picture(place_photos.dhash(Image.open(o["file"])), h) for h in has)]
                for at, pic in enumerate(new, first):
                    try:
                        place_photos.save_picture(db, Image.open(pic["file"]), "news", pic["page"], town=TOWN,
                                                  events=[(n["id"], entry_of(n))], description=shows if pic is c else None,
                                                  credit=n.get("source_name"),  # its post's place, or its outlet
                                                  position=at or None, whole=True if pic is c and flyer else None,
                                                  proposed_by=OWN)
                    except DbError as e:
                        if e.status != 409:
                            raise
                return
            if c["from"] == "now showing":
                return  # it stays
            im = image_of(c)
            if im is None:
                unsaved.add(what)
                return print(f"[photos]   {g['title']}: its small flyer not sharpened here; laid out again next time")
            # Only this step's own picks, never a person's (showing; the function checks too): a new photo replaces its
            # photo and leaves its flyer (the photo shows first anyway); a new flyer, picked over the photo it showed,
            # replaces both, so the flyer shows.
            gone = [r["id"] for r in g.get("retire") or () if r["kind"] == "event" or flyer]
            place_photos.retire(db, gone, OWN, "a better pick for the Event")
            place_photos.save_picture(db, im, "flyer" if flyer else "event", c["page"], town=TOWN,
                                      events=[(e["id"], entry_of(e)) for e in g["events"]], description=shows,
                                      credit=(c.get("by") or g["events"][0].get("source_name")) if POST.search(c["page"]) else None,
                                      proposed_by=OWN)
        except DbError as e:
            if e.status != 409:  # the database's one live photo an Event has: an earlier run's save that got through
                raise
    if not dry_run:
        # Each write its own key, so lines that come late are still saved and a stop leaves only what wasn't sent.
        # prepare clears the file.
        Part(folder / "kept.json").each([k for f in follow for k in (f"follow:{f['event']['id']}", f"looked:{f['event']['id']}")]
                                        + [k for g in groups for k in ([f"photo:{g['key']}"] if g["key"] in picks else [])
                                           + [f"looked:{e['id']}" for e in g["events"]]
                                           + ([f"seen:{g['news']['id']}"] if g.get("news") else [])], save_one)
    kept = [g for g in groups if g["key"] in picks and g["key"] not in unsaved and picks[g["key"]][0]["from"] != "now showing"]
    events = sum(len(g["events"]) for g in groups)
    got = sum(len(g["events"]) for g in kept)
    own = sum(len(g["events"]) for g in kept if picks[g["key"]][0]["from"] != "other post")
    flyers = sum(len(g["events"]) for g in kept if picks[g["key"]][2])
    none = [g["title"] for g in groups if (g["key"] not in picks or g["key"] in unsaved) and not g.get("news")]
    news = [g for g in groups if g.get("news")]
    line = (f"[photos] {got + len(follow)} of {events + len(follow)} new Events got a photo of their own ("
            + (f"{len(follow)} the one kept for their title, " if follow else "") + f"{own} from their own post or page, "
            f"{got - own} from their place's other posts; {flyers} of them their own flyer)" + (f"; none for {len(none)}: " + "; ".join(none[:20])
                                                               if none else "")
            + (f"; {sum(1 for g in news if g['key'] in picks)} of {len(news)} new News got their own photo"
               if news else "")
            + (f"; {stayed} looked at again kept the photo they show" if (stayed := sum(
                len(g["events"]) for g in groups if g["key"] in picks and picks[g["key"]][0]["from"] == "now showing")) else "")
            + (" (dry run: nothing written)" if dry_run else ""))
    print(line)
    return line


# --- The daily dig (BP app docs/plans/dig-deeper 22) ------------------------------------------------
# After keep, each Event still with no photo or flyer of its own walks the free rungs of the Ladder: the person it is
# about, by name; the place's own site; local news. A finder on the routine's own model searches the web (search
# results only) and names pages; dig-sheets reads them politely and lays their pictures out by rung; a picker takes
# the earliest rung's fitting photo by event-photo.md and dig.md's Pick; dig-keep saves it the way keep does, marking
# club_events.photo_dug_at on every Event the dig finished, found or not. One it didn't reach stays unmarked and is
# dug the next morning.

DIG = "the dig"                    # place_photos.proposed_by on the dig's picks
RUNGS = ("name", "site", "news")   # the free rungs, in the order a fit is taken (dig-deeper SPEC, rungs 2 to 4)
PER_RUNG = 2                       # pages read for one Event on one rung
PER_PAGE = 6                       # pictures taken from one page, its share picture first
DIG_MAX = 8                        # pictures laid out for one Event
# An exhibit keeps every piece of its show the dig finds, its page swiping through them, at most 10 (Jesse, 2026-11-17,
# BP app event-photos 25): a gallery's page or post gives up to that many, and a few more are laid out to choose from.
PIECES = 10
PIECES_LAID = 14
PER_FIND = 5                       # Events in one finder's batch
# Never kept from the dig: wire services and stock (the spec's floor), Commons (dropped in dig-deeper 06, and its
# licence wants an author we don't save), Google's copies, and Facebook and Instagram (the paid rung, dig-deeper 23).
NOT_OURS = re.compile(r"gettyimages|shutterstock|istockphoto|alamy|apimages|apnews\.com|\bap\.org|reuters|dreamstime|"
                      r"depositphotos|123rf|unsplash|pexels|pixabay|stock\.adobe|wikimedia|wikipedia|pinterest|"
                      r"googleusercontent|maps\.googleapis|gstatic|google\.com/(?:maps|imgres|search)|facebook\.com|fbcdn|instagram",
                      re.I)
ARTIST_IG = re.compile(r"^https?://(?:www\.)?instagram\.com/(?!p/|reel/|explore/|stories/)([\w.]+)/?$", re.I)


def is_exhibit(e):
    """An exhibit shows work: its card runs a piece in the show, never a crowd or a room from another show (BP app
    event-photos 24, Jesse, 2026-11-17: "for exhibits we need to be trying to find photos of work displayed").
    place_photos.is_exhibit, whose words also make the database's subject art-gallery (event-photos 26)."""
    import place_photos
    return place_photos.is_exhibit(e)


def artist_pages(line):
    """The Instagram pages a finder named for an exhibit's artists, each written one way, as the posts rung reads it."""
    out = []
    for p in line.get("pages") or []:
        m = ARTIST_IG.match(str(p.get("url") or "").strip()) if isinstance(p, dict) and p.get("from") == "artist" else None
        url = m and f"https://www.instagram.com/{m.group(1).lower()}"
        if url and url not in [x["url"] for x in out]:
            out.append({"entry_id": url, "name": f"@{m.group(1)}", "kind": "instagram", "url": url, "artist": True})
    return out


def bare(db, now, since=NEW, weekly=False):
    """The Events the photo step looked at within `since` and left with no live photo or flyer of their own, still to
    come, not dug yet, that take a photo. Weekly: every such Event in the next WEEKLY_AHEAD, found whenever, not dug
    within the week, so a photo its host posted after the first dig still reaches it (dig-deeper 24, the WinterWalk)."""
    today, start = now.astimezone(LOCAL).date(), (now - since).isoformat()
    ahead = f"(event_date.gte.{today},end_at.gte.{today})"
    if weekly:
        dug = f"(photo_dug_at.is.null,photo_dug_at.lt.{(now - timedelta(days=7)).isoformat()})"
        which = (f"&and={quote(f'(or{ahead},or{dug})')}&event_date=lt.{today + WEEKLY_AHEAD}"
                 "&order=event_date")
    else:
        which = f"&photo_dug_at=is.null&photo_checked_at=gte.{quote(start)}&or={quote(ahead)}&order=created_at"
    rows = db.rest("GET", "club_events?select=id,title,event_date,location,description,category,sport,team_ids,"
                          "source_name,source_url,place_entry_id"
                          f"&status=eq.approved&kind=eq.event&friends_only=is.false{which}&limit=300")
    import place_photos
    rows = [r for r in rows if not place_photos.no_photo(r)]
    if not rows:
        return []
    have = {r["event_id"] for r in db.rest("GET", "place_photos?select=event_id&status=eq.live&kind=in.(event,flyer)"
                                                  f"&event_id=in.({','.join(r['id'] for r in rows)})")}
    return [r for r in rows if r["id"] not in have]


def sites_of(entry_ids):
    """{registry entry: its own websites}, so a finder can search the place's own site."""
    import registry
    entries = {e["id"]: e for e in registry.load(find_root())[0]}
    return {i: [s["url"] for s in entries.get(i, {}).get("sources") or []
                if s.get("kind") == "website" and not registry.is_todo(s.get("url", ""))] for i in entry_ids}


def dig(out, now=None, db=None, since=NEW, sites=None, weekly=None):
    """The Events keep left bare, one block per title at its place, in batches for the finders. On WEEKLY_DAY (or
    weekly=True) it also reaches every upcoming Event still bare, however long ago it was found."""
    now = now or datetime.now(timezone.utc)
    if weekly is None:
        weekly = now.astimezone(LOCAL).weekday() == WEEKLY_DAY
    folder = out / "dig"
    if folder.exists():
        for f in folder.iterdir():
            f.unlink()
    folder.mkdir(parents=True, exist_ok=True)
    groups = groups_of(bare(db or Supabase(), now, since, weekly), by=lambda e: e.get("place_entry_id") or e.get("source_name") or "")
    if sites is None:
        sites = sites_of({e["place_entry_id"] for g in groups for e in g["events"] if e.get("place_entry_id")})
    for i, g in enumerate(groups, 1):
        g["key"] = f"d{i}"
        g["exhibit"] = is_exhibit(g["events"][0])
    (folder / "events.json").write_text(json.dumps(groups, indent=1, ensure_ascii=False))
    for i in range(0, len(groups), PER_FIND):
        lines = [json.dumps({"event": g["key"], "title": g["title"], "dates": sorted({x["event_date"] for x in g["events"]}),
                             "host": e.get("source_name") or "", "place": e.get("location") or "",
                             "about": " ".join((e.get("description") or "").split())[:800], "found_on": g["source_url"],
                             "own_site": sites.get(e.get("place_entry_id"), []),
                             **({"exhibit": True} if g["exhibit"] else {})}, ensure_ascii=False)
                 for g in groups[i:i + PER_FIND] for e in [g["events"][0]]]
        (folder / f"find-{i // PER_FIND + 1}.txt").write_text("\n".join(lines) + "\n")
    n = sum(len(g["events"]) for g in groups)
    head = "[dig] weekly pass:" if weekly else "[dig]"
    print(f"{head} {n} Events left bare ({len(groups)} titles) in {(len(groups) + PER_FIND - 1) // PER_FIND} batches for the "
          f"finders ({folder})" if groups else f"{head} no Event left bare")
    return groups


def pages_of(line):
    """A finder's pages for its Event: the free rungs in order, PER_RUNG on each, each page once, none we can't keep."""
    pages, seen = [], set()
    named = [p for p in (line.get("pages") or []) if isinstance(p, dict)]
    for rung in RUNGS:
        on = 0
        for p in named:
            url = str(p.get("url") or "").strip()
            if p.get("from") == rung and url.startswith("http") and not NOT_OURS.search(url) and url not in seen and on < PER_RUNG:
                seen.add(url)
                on += 1
                pages.append({"from": rung, "page": url, "why": " ".join(str(p.get("why") or "").split())[:80]})
    return pages


def page_pictures(page, get=fetch):
    """A page's pictures that may be photos [(url, alt)], its share picture first, and the page's title."""
    import html as htmllib
    import place_photos
    _, raw = get(page)
    title = re.search(r"<title[^>]*>(.*?)</title>", raw, re.I | re.S)
    found = place_photos.from_page(raw, final_url.get(page, page))
    alts = {place_photos.full_size(u): " ".join(htmllib.unescape(a).split()) for u, a in found if a}
    return ([(u, alts.get(u, "")) for u in place_photos.photo_urls(found)],
            " ".join(htmllib.unescape(title.group(1)).split())[:120] if title else "")


def dig_sheets(out, get=fetch, grab=None, minutes=PART_MINUTES):
    """Every page a finder named, read once and politely, its pictures downloaded (each Event's in its own saved
    part, so a stopped part loses none), then laid out on sheets for the pickers, by rung."""
    folder = out / "dig"
    groups = json.loads((folder / "events.json").read_text()) if (folder / "events.json").exists() else []
    found = {ln["event"]: ln for ln in read_items(folder / "pages.jsonl") if isinstance(ln, dict) and ln.get("event")}
    by = {g["key"]: g for g in groups}

    def read_one(key):
        g, cands, failed = by[key], [], []
        per, most = (PIECES, PIECES_LAID) if g.get("exhibit") else (PER_PAGE, DIG_MAX)
        for p in pages_of(found[key]):
            try:
                pics, title = page_pictures(p["page"], get)
            except Exception as x:
                failed.append(f"{g['title']}: {p['page']} would not read ({str(x)[:80]})")
                continue
            cands += [{"url": u, "about": a, "from": p["from"], "page": p["page"], "title": title, "why": p["why"]}
                      for u, a in pics[:per] if not NOT_OURS.search(u)]
        g["cands"] = cands
        failed += download([g], folder, grab, n=int(key[1:]) * 100, most=most)
        (folder / f"{key}.json").write_text(json.dumps({"cands": g["cands"], "failed": failed}, ensure_ascii=False))

    keys = [g["key"] for g in groups if g["key"] in found]
    left = Part(folder / "read.json", deadline(minutes)).each(keys, read_one)
    if left:
        print(f"[dig] run again: {len(keys) - left} of {len(keys)} Events' pages read")
        return None
    laid, on = [], {}
    for k in keys:
        r = json.loads((folder / f"{k}.json").read_text())
        laid.append({**by[k], "cands": r["cands"]})
        for c in r["cands"]:
            on.setdefault(c["url"], set()).add(c["page"])
        for ln in r["failed"]:
            print(f"[dig]   {ln}")
    for g in laid:  # a picture on two pages is the site's own (WJON's ad portrait on every story), not this Event's
        g["cands"] = [c for c in g["cands"] if len(on[c["url"]]) < 2]
    n = sheets(laid, folder)
    (folder / "laid.json").write_text(json.dumps(laid, indent=1, ensure_ascii=False))
    with_pics = sum(1 for g in laid if g["cands"])
    print(f"[dig] laid out: {with_pics} of {len(groups)} titles with pictures on {n} sheets"
          + (f"; {len(groups) - len(keys)} no finder answered" if len(keys) < len(groups) else ""))
    return laid


def free_round(folder):
    """The free rungs' state: (groups, the finders' lines, the groups laid out, the pickers' picks, the groups the free
    rungs finished: their finder answered, their pages were read, and their pictures, if any, were judged)."""
    groups = json.loads((folder / "events.json").read_text()) if (folder / "events.json").exists() else []
    found = {ln["event"]: ln for ln in read_items(folder / "pages.jsonl") if isinstance(ln, dict) and ln.get("event")}
    laid = {g["key"]: g for g in (json.loads((folder / "laid.json").read_text()) if (folder / "laid.json").exists() else [])}
    lines = read_items(folder / "picks.jsonl")
    answered = {ln.get("event") for ln in lines if isinstance(ln, dict)}
    reached = [g for g in groups if g["key"] in laid and (not laid[g["key"]]["cands"] or g["key"] in answered)]
    return groups, found, laid, plan(lines, list(laid.values())), reached


# --- The paid rung (BP app dig-deeper 23) -----------------------------------------------------------
# A title the free rungs left bare, whose place has a Facebook or Instagram page on the town's list
# (sources/social/<town>.json), gets that place's posts of the last year read through the dig's own Apify tasks: the
# place's own pictures of its own people (Jesse, 2026-11-07: "thats were the accuracy is"). Last, since it alone costs
# money: at most 10¢ a place and $5 in Apify's month (dig-deeper 07); at the limit the rest stay with the free rungs.

# The social watch's own cheaper actors (social.ACTORS, BP app sourcing-costs 02): a Facebook post 0.18¢, an Instagram one
# 0.04¢, so a place's 12 posts cost about 2¢ and 0.5¢, well inside its share
POSTS_ACTORS = {"facebook": social.ACTORS[("busy", "facebook")][0], "instagram": social.ACTORS[("busy", "instagram")][0]}
POSTS_SHARE = {"facebook": 0.06, "instagram": 0.04}  # a place's 10¢ at most
PER_PLACE = sum(POSTS_SHARE.values())
POSTS_READ = 12             # posts read on one page, inside its share
POSTS_MONTH = 5.0           # the dig's Apify dollars in Apify's month, the 21st to the 20th
FIRST_CYCLE = datetime(2026, 11, 21, tzinfo=timezone.utc)  # the first Apify month the dig may spend in
POLL = 15                   # seconds between looks at a run still going
TITLE_WORD = re.compile(r"[a-z]{4,}")
COMMON = {"with", "from", "your", "this", "that", "night", "class", "event", "minutes", "free", "join", "come", "open"}


FB_PAGE = re.compile(r"^https?://(?:www\.|m\.)?facebook\.com/(?!permalink|story|events|groups|photo|watch|share)([\w.-]+)/(?:posts|photos|videos)/")


def posts_pages(groups, listed, found=None):
    """{group key: its place's Facebook and Instagram pages on the list}, by registry entry, else by the host's name,
    else the Facebook page whose post the Event was found on (the WinterWalk festival's, 2026-11-07); never a page
    Facebook hides from logged-out readers. An exhibit adds its artists' Instagram pages its finder named (`found`)."""
    by_entry, by_name = {}, {}
    for p in listed:
        if p.get("kind") in POSTS_ACTORS and not p.get("hidden"):
            by_entry.setdefault(p["entry_id"], []).append(p)
            by_name.setdefault(place_key(p.get("name") or ""), []).append(p)
    out = {}
    for g in groups:
        e = g["events"][0]
        got = by_entry.get(e.get("place_entry_id")) or by_name.get(place_key(e.get("source_name") or ""))
        own = FB_PAGE.match(g.get("source_url") or "")
        if not got and own:
            url = f"https://www.facebook.com/{own.group(1)}"
            got = [{"entry_id": url, "name": e.get("source_name") or "", "kind": "facebook", "url": url}]
        if g.get("exhibit"):
            got = (got or []) + artist_pages((found or {}).get(g["key"], {}))
        if got:
            out[g["key"]] = got
    return out


def dig_spend(now):
    """What the dig's own Apify tasks (bp-dig-*) spent in Apify's own month (the 21st to the 20th), never the social
    watch's. Before FIRST_CYCLE, the whole $5 as if spent: the account's cap was set before the dig existed
    (Jesse, 2026-11-09), so the dig stays on its free rungs until Apify's month resets."""
    start = datetime.fromisoformat(social.api("GET", "/users/me/limits")["data"]["monthlyUsageCycle"]["startAt"]
                                   .replace("Z", "+00:00"))
    if start < FIRST_CYCLE:
        return POSTS_MONTH
    total = 0.0
    for name, t in social.by_name("/actor-tasks").items():
        if name.startswith("bp-dig-"):
            for r in social.api("GET", f"/actor-tasks/{t['id']}/runs?desc=true&limit=200")["data"]["items"]:
                if datetime.fromisoformat(r["startedAt"].replace("Z", "+00:00")) >= start:
                    total += float(r.get("usageTotalUsd") or 0)
    return total


def start_posts(kind, urls, cap, now):
    """One run of the dig's task for `kind` (made the first time) on these pages, capped at `cap` dollars; its id."""
    name = f"bp-dig-{kind}"
    tasks = social.by_name("/actor-tasks")
    task = tasks.get(name)
    tid = (task["id"] if task and social.on_actor(task, POSTS_ACTORS[kind])  # made the first time, again on a new actor
           else social.put_task(tasks, name, POSTS_ACTORS[kind], {"options": {"timeoutSecs": 600}}))
    since = (now - timedelta(days=365)).astimezone(LOCAL).date().isoformat()
    body = dict(social.actor_input(kind, urls, since), resultsLimit=POSTS_READ)
    return social.api("POST", f"/actor-tasks/{tid}/runs?waitForFinish=0&maxTotalChargeUsd={cap:.2f}", body)["data"]["id"]


def about_it(title, text):
    """How many of the title's words a post says: a post about this kind of Event goes first."""
    words = set(TITLE_WORD.findall(title.lower())) - COMMON
    return len(words & set(TITLE_WORD.findall((text or "").lower())))


def dig_posts(out, now=None, grab=None, minutes=PART_MINUTES, listed=None, wait=POLL):
    """The paid rung: the free rungs' bare titles with a page on the list get their places' posts read (one run a kind
    for every place, started once and saved), then each title's pictures, posts about it first, laid out for the
    pickers in dig/posts/. A title the person rung found goes no further; one with a site or news photo does, that photo
    laid out beside its place's posts, and the picker keeps whichever fits it best. Run again while it says so: Apify's
    runs take minutes."""
    import time
    now = now or datetime.now(timezone.utc)
    folder, stop = out / "dig" / "posts", deadline(minutes)
    folder.mkdir(parents=True, exist_ok=True)
    state = Part(folder / "state.json", empty={})
    s = state.saved
    if "runs" not in s:
        _, found, _, picks, reached = free_round(out / "dig")
        bare = [g for g in reached if g["key"] not in picks or picks[g["key"]][0]["from"] != "name"]
        pages = posts_pages(bare, social.all_pages(find_root()) if listed is None else listed, found)
        places = {}
        for k, ps in pages.items():
            places.setdefault(ps[0]["entry_id"], []).append(k)
        spent = dig_spend(now) if places else 0.0
        room = max(0, int((POSTS_MONTH - spent) / PER_PLACE + 1e-9))
        s = {"spent": spent, "groups": [k for p in sorted(places)[:room] for k in places[p]],
             "skipped": [k for p in sorted(places)[room:] for k in places[p]], "runs": {}}
        s["pages"] = {k: pages[k] for k in s["groups"]}
        for kind in POSTS_ACTORS:  # each run's id saved the moment it starts: a part run again never starts it twice
            mine = [p for k in s["groups"] for p in s["pages"][k] if p["kind"] == kind]
            if mine:
                s["runs"][kind] = start_posts(kind, sorted({p["url"] for p in mine}),
                                              POSTS_SHARE[kind] * len({p["entry_id"] for p in mine}), now)
                state.save(s)
        state.save(s)
    while True:
        runs = {kind: social.api("GET", f"/actor-runs/{rid}")["data"] for kind, rid in s["runs"].items()}
        if all(r["status"] in social.DONE for r in runs.values()):
            break
        if late(stop):
            print(f"[dig] run again: Apify still reading the posts of {len(s['groups'])} titles' places")
            return None
        time.sleep(wait)
    s["cost"] = round(sum(float(r.get("usageTotalUsd") or 0) for r in runs.values()), 4)
    state.save(s)
    by_url = {social.canon(p["url"]): p for k in s["groups"] for p in s["pages"][k]}
    rows_of = {}
    for kind, r in runs.items():
        for row in social.items(r["defaultDatasetId"]):
            p = None if row.get("error") else social.page_of(social.src_of(row), by_url)
            if p:
                rows_of.setdefault(social.canon(p["url"]), []).append({**row, "_task": f"bp-dig-{kind}"})
    free, _, _, chose, _ = free_round(out / "dig")
    groups = {g["key"]: g for g in free}

    def read_one(key):
        g = groups[key]
        rows = [(pg, r) for pg in s["pages"][key] for r in rows_of.get(social.canon(pg["url"]), [])]
        rows.sort(key=lambda x: (about_it(g["title"], x[1].get("text") or x[1].get("caption")), posted(x[1])), reverse=True)
        g["cands"] = [{**p, "from": "posts", "page": r.get("url") or r.get("inputUrl") or "", "posted": posted(r)[:10],
                       "title": " ".join(str(r.get("text") or r.get("caption") or "").split())[:160],
                       **({"why": f"the artist {pg['name']}'s own post", "credit": pg["name"]} if pg.get("artist")
                          else {"why": "its place's own post"})}
                      for pg, r in rows for p in pictures(r)[:PIECES if g.get("exhibit") else 2]]
        failed = download([g], folder, grab, n=int(key[1:]) * 100 + 50, most=PIECES_LAID if g.get("exhibit") else DIG_MAX)
        # the free rungs' choice rides along, so the picker keeps whichever fits best (Jesse, 2026-11-07: "having judgment")
        g["cands"] = ([chose[key][0]] if key in chose else []) + g["cands"]
        (folder / f"{key}.json").write_text(json.dumps({"cands": g["cands"], "failed": failed}, ensure_ascii=False))

    left = Part(folder / "read.json", stop).each(s["groups"], read_one)
    if left:
        print(f"[dig] run again: {len(s['groups']) - left} of {len(s['groups'])} titles' posts laid out")
        return None
    laid = []
    for k in s["groups"]:
        r = json.loads((folder / f"{k}.json").read_text())
        laid.append({**groups[k], "cands": r["cands"]})
        for ln in r["failed"]:
            print(f"[dig]   {ln}")
    n = sheets(laid, folder)
    (folder / "laid.json").write_text(json.dumps(laid, indent=1, ensure_ascii=False))
    print(f"[dig] posts laid out: {sum(1 for g in laid if g['cands'])} of {len(laid)} titles with pictures on {n} sheets, "
          f"${s['cost']:.2f} on Apify" + (f"; the month's ${POSTS_MONTH:.0f} is spent, {len(s['skipped'])} titles' posts not read"
                                          if s["skipped"] else ""))
    return laid


def dig_keep(out, dry_run=False, db=None, now=None):
    """The pickers' picks saved as each Event's photo, credited to the page or post it came from: the person's by name,
    else the best fit of the free rungs' photo and its place's own posts, which one picker saw side by side (Jesse,
    2026-11-07: "best fitting and having judgment"). photo_dug_at marked on every Event the dig finished: the free rungs did, and so did
    its place's posts when it went on to them. One the dig didn't finish stays unmarked for the next morning, and so
    does one left bare when the month's money for posts was spent: a look that leaves its host's posts unread is no
    look (Jesse, 2026-12-09, BP app come-back 04 and 08; the morning report's Data health counts a dug Event as looked)."""
    import place_photos
    folder = out / "dig"
    groups, found, laid, picks, reached = free_round(folder)
    pf = folder / "posts"
    s = json.loads((pf / "state.json").read_text()) if (pf / "state.json").exists() else {}
    plaid = {g["key"]: g for g in (json.loads((pf / "laid.json").read_text()) if (pf / "laid.json").exists() else [])}
    plines = read_items(pf / "picks.jsonl")
    panswered = {ln.get("event") for ln in plines if isinstance(ln, dict)}
    ppicks = plan(plines, list(plaid.values()))
    sent, skipped = set(s.get("groups") or []), set(s.get("skipped") or [])
    posts_done = {k for k in sent if k in plaid and (not plaid[k]["cands"] or k in panswered)}
    named = {k for k, v in picks.items() if v[0]["from"] == "name"}
    done = [g for g in reached if g["key"] in named or g["key"] not in sent or g["key"] in posts_done]

    free_pieces = pieces_of(read_items(folder / "picks.jsonl"), list(laid.values()))
    post_pieces = pieces_of(plines, list(plaid.values()))

    def pick_of(k):  # the person by name; else, when it went on to its posts, the posts picker's (it saw the free pick too)
        free, posts = (laid.get(k), picks.get(k), free_pieces.get(k, [])), (plaid.get(k), ppicks.get(k), post_pieces.get(k, []))
        return (free if k in named else (posts if k in ppicks else None) if k in sent
                else free if k in picks else None)
    chosen = {g["key"]: pick_of(g["key"]) for g in done if pick_of(g["key"])}
    db = db or (None if dry_run else Supabase())
    stamp = (now or datetime.now(timezone.utc)).isoformat()
    group_of, unsaved = {e["id"]: g["key"] for g in done for e in g["events"]}, set()

    def save_one(key):
        kind, what = key.split(":", 1)
        if kind == "dug" and group_of.get(what) in unsaved:
            return
        if kind == "dug":
            return db.rest("PATCH", f"club_events?id=eq.{what}", {"photo_dug_at": stamp}, prefer="return=minimal")
        g, (c, shows, flyer), more = chosen[what]
        im = image_of(c)
        if im is None:
            unsaved.add(what)
            return print(f"[dig]   {g['title']}: its small flyer not sharpened here; dug again next time")
        # An exhibit's pick leads at 0 and its other pieces follow it, in the picker's order (event-photos 25).
        for at, (pic, image) in enumerate([(c, im)] + [(p, None) for p in more]):
            try:
                place_photos.save_picture(db, image or image_of(pic), "flyer" if flyer else "event", pic["page"], town=TOWN,
                                          events=[(e["id"], entry_of(e)) for e in g["events"]],
                                          description=shows if at == 0 else None, position=at or None,
                                          credit=pic.get("credit") or (g["events"][0].get("source_name") if POST.search(pic["page"]) else None),
                                          proposed_by=DIG)
            except DbError as e:
                if e.status != 409:  # the Event's live photo at that place: an earlier run's save that got through
                    raise
    if not dry_run:
        Part(folder / "kept.json").each([k for g in done for k in ([f"photo:{g['key']}"] if g["key"] in chosen else [])
                                         + ([f"dug:{e['id']}" for e in g["events"]]
                                            if g["key"] in chosen or g["key"] not in skipped else [])], save_one)
    count = lambda gs: sum(len(g["events"]) for g in gs)
    got = [g for g in done if g["key"] in chosen and g["key"] not in unsaved]
    per = ", ".join(f"{r} {count([g for g in got if chosen[g['key']][1][0]['from'] == r])}" for r in RUNGS + ("posts",))
    flyers = count([g for g in got if chosen[g["key"]][1][2]])
    sets = [g for g in got if chosen[g["key"]][2]]
    still = [g for g in done if g["key"] not in chosen or g["key"] in unsaved]
    waiting = [g for g in groups if g not in done]

    def tried(g):
        rungs = [r for r in RUNGS if any(p["from"] == r for p in pages_of(found.get(g["key"], {})))]
        return ("an exhibit: find its work by hand; " if g.get("exhibit") else "") + (
            f"pages on {', '.join(rungs)}" if rungs else "no page found") + (
            "; its place's posts read" if g["key"] in sent else "; the month's money for posts was spent"
            if g["key"] in skipped else "")

    def why_waiting(g):
        k = g["key"]
        return ("no finder answered" if k not in found else "pages not all read" if k not in laid
                else "its pictures not judged" if k not in [x["key"] for x in reached]
                else "its place's posts not read" if k not in plaid else "its posts' pictures not judged")
    out_lines = [f"[dig] {count(groups)} Events left bare by the photo step: {count(got)} got a photo ({per}"
                 + (f"; {flyers} of them a flyer" if flyers else "")
                 + (f"; {count(sets)} exhibits with {sum(len(chosen[g['key']][2]) + 1 for g in sets)} pieces" if sets else "")
                 + f"), {count(still)} still bare, "
                 f"{count(waiting)} waiting for the next morning" + (" (dry run: nothing written)" if dry_run else "")]
    if s.get("runs"):
        out_lines.append(f"[dig] Apify for the dig: ${float(s.get('cost') or 0):.2f} this morning, "
                         f"${float(s.get('spent') or 0) + float(s.get('cost') or 0):.2f} of ${POSTS_MONTH:.0f} this month")
    out_lines += [f"[dig]   still bare: {g['title']} ({tried(g)})" for g in still]
    out_lines += [f"[dig]   waiting: {g['title']} ({why_waiting(g)})" for g in waiting]
    print("\n".join(out_lines))
    return out_lines


# --- The photo judge (BP app event-photos 30) -------------------------------------------------------
# A second look at what the picks put live: each photo this step or the dig picked that no judge has seen, the one its
# Event's or News's card leads with, laid out alone with what it runs on for a judge on the routine's own model
# (sources/models/photo-judge.md; Jesse, 2026-11-22: "the goal is for people scrolling to feel interested from the
# photo and has to relate to event or post"). The picker picked it, so a judge's run or weak agrees and it stays; down
# takes it off, the card falls back to its place's own picture, and the report names it. A person's keep was his look.

PER_JUDGE = 10    # photos in one judge's batch
VERDICTS = ("run", "weak", "down")


def to_judge(db, now):
    """One block per picture file: every live pick no judge has seen that leads a card still showing (Jesse,
    2026-11-22: "why not just look at every photo"), an upcoming Event's (soonest first) before a News of the last 30
    days (newest first)."""
    today = now.astimezone(LOCAL).date()
    mine = f"&status=eq.live&judged=is.null&proposed_by=in.{in_list({OWN, DIG})}&position=eq.0"
    # The key is named (`!event_id`): event_photo_fit links the two tables as well, and a bare club_events is refused as
    # unclear (HTTP 300), which stopped the whole judge on 2026-12-30.
    rows = db.rest("GET", "place_photos?select=id,url,kind,source_url,club_events!event_id!inner(title,event_date,location,description,status)"
                          f"{mine}&kind=in.(event,flyer)&club_events.status=eq.approved"
                          f"&club_events.or={quote(f'(event_date.gte.{today},end_at.gte.{today})')}") or []
    news = db.rest("GET", "place_photos?select=id,url,kind,source_url,board_items!inner(title,blurb,source_name,status,created_at)"
                          f"{mine}&kind=eq.news&board_items.status=in.(published,community)"
                          f"&board_items.created_at=gte.{quote((now - timedelta(days=30)).isoformat())}") or []
    blocks = {}
    for r in rows:
        b = blocks.setdefault(r["url"], {"url": r["url"], "ids": [], "events": [], "flyer": r["kind"] == "flyer",
                                         "found_on": r.get("source_url") or ""})
        b["ids"].append(r["id"])
        b["events"].append(r["club_events"])
    for r in news:
        blocks.setdefault(r["url"], {"url": r["url"], "ids": [], "news": r["board_items"],
                                     "found_on": r.get("source_url") or ""})["ids"].append(r["id"])
    out = sorted((b for b in blocks.values() if "events" in b), key=lambda b: min(e["event_date"] for e in b["events"]))
    out += sorted((b for b in blocks.values() if "news" in b), key=lambda b: b["news"]["created_at"], reverse=True)
    return out


MATCH_MOST = 60   # Events with a matched photo judged in one morning; the rest wait for the next


def to_match(db):
    """One block per matched photo and title: the upcoming Events, games aside, showing a photo nobody picked for them (a
    scene of their place's kind of Event, or its cover) that no judge has seen on that Event (public.photos_to_match; BP
    app event-photos 38, Jesse, 2026-12-29: a Johnnies game on a high school tournament)."""
    blocks = {}
    for r in db.rest("POST", "rpc/photos_to_match", {"p_most": MATCH_MOST}) or []:
        b = blocks.setdefault((r["url"], r["title"]), {"url": r["url"], "matched": True, "host": r["host"], "shows": r["shows"] or "",
                                                       "found_on": r["source_url"] or "", "pairs": [], "events": []})
        b["pairs"].append({"event_id": r["event_id"], "photo_id": r["photo_id"], "title": r["title"]})
        b["events"].append({"title": r["title"], "event_date": r["event_date"], "location": r["location"], "description": r["about"]})
    return list(blocks.values())


def judge_line(key, b, image):
    """A judge's line for one picture: what it runs on and the page it was found on, nothing of why it was picked."""
    if "news" in b:
        n = b["news"]
        return {"photo": key, "image": image, "title": n["title"], "place": n.get("source_name") or "",
                "about": " ".join((n.get("blurb") or "").split())[:800], "found_on": b["found_on"], "news": True}
    e = b["events"][0]
    return {"photo": key, "image": image, "title": " / ".join(sorted({x["title"] for x in b["events"]})),
            "dates": sorted({x["event_date"] for x in b["events"]}), "place": e.get("location") or "",
            "about": " ".join((e.get("description") or "").split())[:800], "found_on": b["found_on"],
            **({"flyer": True} if b.get("flyer") else {}), **({"exhibit": True} if is_exhibit(e) else {}),
            **({"matched": True, "host": b["host"], "shows": b["shows"]} if b.get("matched") else {})}


# The Event page's top as the app draws it (iOS EventLook, EventPage.tooSmall): 402 x 410 pt at 3x, filled by a photo
# stretched at most 1.10; past that it shows whole, at most 420 pt tall, over a blur of itself, as a flyer does.
PAGE_PT, PAGE_SCALE, MOST_STRETCH, WHOLE_MAX_PT = (402, 410), 3, 1.10, 420


def shown_whole(size):
    """Whether the Event page shows a photo of `size` (w, h px) whole rather than filling its top."""
    w, h = size
    return max(PAGE_PT[0] * PAGE_SCALE / w, PAGE_PT[1] * PAGE_SCALE / h) > MOST_STRETCH


def frames(src, dest, h=600):
    """The photo as the Event page and the Daily (4:5) show it, side by side: the judge's Frame step (Jesse, 2026-12-14,
    of a 1067 x 1600 pizza close-up the page showed whole, a narrow strip over a blur: "bad crop on Event page")."""
    from PIL import Image, ImageFilter
    im = Image.open(src).convert("RGB")
    w, ih = im.size

    def fill(a):
        # ponytail: cut around the centre; the app cuts around the photo's focus (iOS FeedCardImageLoader), so a subject
        # off centre reads better in the app than here. Pass the focus in if the judge's frame calls drift.
        cw, ch = (ih * a, ih) if w / ih > a else (w, w / a)
        x, y = (w - cw) / 2, (ih - ch) / 2
        return im.crop((round(x), round(y), round(x + cw), round(y + ch))).resize((round(h * a), h))

    page_a = PAGE_PT[0] / PAGE_PT[1]
    if shown_whole(im.size):
        page = fill(page_a).filter(ImageFilter.GaussianBlur(h / 20))
        top, most = round(h * 62 / PAGE_PT[1]), round(h * WHOLE_MAX_PT / PAGE_PT[1])
        pw = page.width
        ph = min(round(pw * ih / w), most - top)
        page.paste(im.resize((round(ph * w / ih), ph)), ((pw - round(ph * w / ih)) // 2, top))
    else:
        page = fill(page_a)
    tiles = [page, fill(4 / 5)]
    strip = Image.new("RGB", (sum(t.width for t in tiles) + 20, h), "white")
    strip.paste(tiles[0], (0, 0))
    strip.paste(tiles[1], (tiles[0].width + 20, 0))
    strip.save(dest)


def judge(out, now=None, db=None, grab=None):
    """The pictures to judge downloaded to judge/p<n>.png and laid out PER_JUDGE to a batch; the folder starts empty.
    look-N.txt lays the Events' photos out alone for a looker who never sees a title (event-photos 32); a News, a flyer
    and an exhibit's work need no glance."""
    import place_photos
    grab = grab or place_photos.download
    folder = out / "judge"
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    laid, lines, looks, failed = {}, [], [], []
    db = db or Supabase()
    for i, b in enumerate(to_judge(db, now or datetime.now(timezone.utc)) + to_match(db), 1):
        key, dest = f"p{i}", folder / f"p{i}.png"
        try:
            grab(b["url"], dest)
        except Exception as e:  # tried again the next morning
            failed.append(f"[judge]   p{i} would not download ({' '.join(str(e).split())[:80]})")
            continue
        line = judge_line(key, b, str(dest))
        if not b.get("flyer"):  # a flyer shows whole in every frame
            try:
                frames(dest, folder / f"p{i}-frames.png")
                line["frames"] = str(folder / f"p{i}-frames.png")
            except Exception:  # judged on the photo alone
                pass
        laid[key] = {**({"pairs": b["pairs"]} if b.get("matched") else {"ids": b["ids"]}), "title": line["title"]}
        lines.append(json.dumps(line, ensure_ascii=False))
        if not any(line.get(k) for k in ("news", "flyer", "exhibit")):
            looks.append(json.dumps({"photo": key, "image": str(dest)}))
    (folder / "laid.json").write_text(json.dumps(laid, indent=1, ensure_ascii=False))
    for name, rows in (("batch", lines), ("look", looks)):
        for n, i in enumerate(range(0, len(rows), PER_JUDGE), 1):
            (folder / f"{name}-{n}.txt").write_text("\n".join(rows[i:i + PER_JUDGE]) + "\n")
    said = (f"[judge] laid out {len(lines)} photos in {-(-len(lines) // PER_JUDGE)} batches" if lines
            else "[judge] nothing to judge")
    print("\n".join([said] + failed))
    return said


def said_in(folder, name, laid):
    """The verdicts in one answers file, by photo key; a line for a photo never laid out is left out."""
    return {ln["photo"]: ln for ln in read_items(folder / name)
            if isinstance(ln, dict) and ln.get("photo") in laid and ln.get("verdict") in VERDICTS}


def laid_out(folder):
    return json.loads((folder / "laid.json").read_text()) if (folder / "laid.json").exists() else {}


def judge_second(out):
    """The matched photos the first judge sent down, laid out again word for word for a judge that isn't told: a photo
    comes off an Event only when two say so (two_checks)."""
    folder = out / "judge"
    laid = laid_out(folder)
    downs = {k for k, ln in said_in(folder, "verdicts.jsonl", laid).items() if ln["verdict"] == "down" and "pairs" in laid[k]}
    for f in folder.glob("second-*.txt"):
        f.unlink()
    lines = [x for f in sorted(folder.glob("batch-*.txt")) for x in f.read_text().splitlines() if json.loads(x)["photo"] in downs]
    for n, i in enumerate(range(0, len(lines), PER_JUDGE), 1):
        (folder / f"second-{n}.txt").write_text("\n".join(lines[i:i + PER_JUDGE]) + "\n")
    said = (f"[judge] laid out {len(lines)} photos for a second judge in {-(-len(lines) // PER_JUDGE)} batches" if lines
            else "[judge] nothing for a second judge")
    print(said)
    return said


def keep_matches(laid, first, second, db, dry_run):
    """Each matched photo's verdict on its Events (public.save_photo_fit): down only when both judges said so, else a split,
    which stays. One the second judge didn't answer waits. Returns the report's lines."""
    from two_checks import agree, record_rest, told
    splits, settled = [], {}
    for k, ln in first.items():
        if "pairs" not in laid[k]:
            continue
        v = ln["verdict"]
        if v == "down":
            both = agree("Is it wrong on this Event?", {"id": f"{laid[k]['pairs'][0]['photo_id']} on {laid[k]['title']}"[:200]},
                         told("yes", second[k]["verdict"] == "down" if k in second else None), agent="photo-match", record=splits.append)
            v = None if both is None else "down" if both else "split"
        if v:
            settled[k] = v
    if settled and not dry_run:
        db.rest("POST", "rpc/save_photo_fit", {"p_rows": [{**p, "verdict": v, "why": " ".join(str(first[k].get("why") or "").split())[:200]}
                                                          for k, v in settled.items() for p in laid[k]["pairs"]]})
        record_rest(db, splits)
    n, total = Counter(settled.values()), sum("pairs" in b for b in laid.values())
    if not total:
        return []
    return [f"[judge] {len(settled)} of {total} matched photos judged on their Event: {n['run']} run, {n['weak']} weak, "
            f"{n['down']} taken off, {n['split']} split" + (f"; {total - len(settled)} wait" if total > len(settled) else "")] + [
            f"[judge]   {'taken off' if v == 'down' else 'split, it stays'}: {laid[k]['title']}: {first[k].get('why')}"
            for k, v in settled.items() if v in ("down", "split")]


def judge_keep(out, dry_run=False, db=None):
    """Each verdict on its picture's rows (public.judge_photos); down retires them (by retire_pictures), so each card falls back to its
    place's own picture. A picture no judge answered stays unjudged for the next morning. The lines go in the morning's
    report (finish)."""
    folder = out / "judge"
    everything = laid_out(folder)
    first = said_in(folder, "verdicts.jsonl", everything)
    db = db or (None if dry_run else Supabase())
    laid = {k: b for k, b in everything.items() if "ids" in b}
    said = {k: ln for k, ln in first.items() if k in laid}
    for key, ln in said.items():
        if not dry_run:  # the database's function: the Watch key may take down only these steps' own picks
            db.rest("POST", "rpc/judge_photos", {"p_ids": laid[key]["ids"], "p_verdict": ln["verdict"],
                                                 "p_why": " ".join(str(ln.get("why") or "").split())[:200]})
    n = Counter(ln["verdict"] for ln in said.values())
    lines = [f"[judge] {len(said)} of {len(laid)} photos judged: {n['run']} run, {n['weak']} weak, {n['down']} taken down"
             + (f"; {len(laid) - len(said)} wait for the next morning" if len(said) < len(laid) else "")
             + (" (dry run: nothing written)" if dry_run else "")]
    lines += [f"[judge]   taken down: {laid[k]['title']}: {ln.get('why')}" for k, ln in said.items() if ln["verdict"] == "down"]
    lines += keep_matches(everything, first, said_in(folder, "second.jsonl", everything), db, dry_run)
    if everything and not dry_run:
        (folder / "report.txt").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))
    return lines


# --- Self-test --------------------------------------------------------------------------------------

def selftest():
    import tempfile
    from PIL import Image
    ok, bad = 0, 0

    def check(cond, what):
        nonlocal ok, bad
        ok, bad = ok + bool(cond), bad + (not cond)
        print(("  ok   " if cond else "  FAIL ") + what)

    check(full_size("https://scontent.xx.fbcdn.net/v/a.png?stp=dst-jpg&cstp=mx1536x2048&ctp=s590x590&oh=1")
          == "https://scontent.xx.fbcdn.net/v/a.png?stp=dst-jpg&cstp=mx1536x2048&oh=1", "a Facebook picture asked for full size")
    check(post_key("https://www.facebook.com/SJUJohnnies/posts/pfbid0LVC?x=1") == "pfbid0LVC"
          and post_key("https://www.instagram.com/p/DfFG3nHkVH3/") == "DfFG3nHkVH3"
          and post_key("https://www.facebook.com/events/2380009089072052") == "2380009089072052", "one post however it's written")
    listed = [{"title": "Boys Swim vs Brainerd · JV", "category": "watch_sports"},
              {"title": "The Little Mermaid", "category": "art_theater", "source_url": "https://gobound.com/direct/x"},
              {"title": "SJU Football: NCAA Second Round", "category": "watch_sports", "sport": "Football", "team_ids": None,
               "source_url": "https://gojohnnies.com/news/2026/11/16/football-johnnies-to-host-ncaa-second-round-game-nov-28"}]
    seen = type("Db", (), {"rest": lambda self, *a, **k: listed})()
    check([r["title"] for r in todo(seen, datetime(2026, 11, 3, tzinfo=timezone.utc))] == ["The Little Mermaid", "SJU Football: NCAA Second Round"],
          "a meet is left out, a school's play and a playoff without logos are looked at (place_photos.is_sport)")
    knights = [{"id": "k1", "title": "Knights of Columbus Breakfast", "place_entry_id": "church-jospehs-st", "category": "dining"},
               {"id": "k2", "title": "Breakfast", "place_entry_id": "church-jospehs-st", "category": "dining",
                "description": "Knights of Columbus hosts breakfast at Heritage Hall."},
               {"id": "k3", "title": "Knights of Columbus", "place_entry_id": "church-jospehs-st", "category": "faith"},
               {"id": "k4", "title": "Knights of Columbus Breakfast", "place_entry_id": "another-church", "category": "dining"}]
    off = type("Db", (), {"rest": lambda self, method, path, *a, **k: [dict(e) for e in knights] if path.startswith("club_events") else []})()
    at = datetime(2026, 12, 27, 12, tzinfo=timezone.utc)
    check([[e["id"] for e in step] for step in (todo(off, at), todo_again(off, at), bare(off, at), bare(off, at, weekly=True))]
          == [["k3", "k4"]] * 4,
          "an Event Jesse took off photos is left out of every look, under both its titles; its host's other Events aren't")

    post = lambda url, owner_, pics, **more: {"_task": "bp-busy-facebook", "url": url, "pageName": owner_,
                                              "media": [{"__typename": "Photo", "image": {"uri": u}, "photo_image": {"uri": u},
                                                         "ocrText": about} for u, about in pics], **more}
    rows = [post("https://www.facebook.com/prep/posts/pfbidPLAY", "Prep", [("https://x.fbcdn.net/flyer.jpg?ctp=s590x590", "May be an image of text")]),
            post("https://www.facebook.com/prep/posts/pfbidCAST", "Prep", [("https://x.fbcdn.net/cast.jpg", "May be an image of 6 people"),
                                                                           ("https://x.fbcdn.net/menu.jpg", "May be an image of text that says MENU")],
                 text="Our cast at last spring's  musical"),
            post("https://www.facebook.com/shop/posts/pfbidSHOP", "Shop", [("https://x.fbcdn.net/shop.jpg", "")]),
            post("https://www.facebook.com/rescue/posts/pfbidLINK", "Rescue", [("https://x.fbcdn.net/tattoo.jpg", "")],
                 text="Join us! https://www.facebook.com/events/2380009089072052")]
    g = {"source_url": "https://www.facebook.com/prep/posts/pfbidPLAY", "title": "Fall Play", "events": []}
    got = from_posts(g, rows)
    check([(c["url"], c["from"]) for c in got] == [("https://x.fbcdn.net/flyer.jpg", "post"), ("https://x.fbcdn.net/cast.jpg", "other post"),
                                                    ("https://x.fbcdn.net/menu.jpg", "other post")],
          "its post's flyer, full size, then the same page's photos and flyers, never another page's")
    check([c["url"] for c in from_posts({"source_url": "https://www.facebook.com/events/2380009089072052", "events": []}, rows)]
          == ["https://x.fbcdn.net/tattoo.jpg"], "an Event a post links to takes that post's pictures")
    check(from_posts({"source_url": "https://www.facebook.com/x/posts/pfbidGONE", "events": []}, rows) == [], "a post not read: none")
    check(from_posts({"source_url": "https://www.facebook.com/x/videos/123/", "events": []}, rows + [post("https://www.facebook.com/y/videos/9/", "Y", [("https://x.fbcdn.net/y.jpg", "")])]) == [],
          "a link that names no post takes none, not another place's post that names none either")
    shared = [post("https://www.facebook.com/csbsju/posts/pfbidART", "csbsju", [("https://external.fbcdn.net/emg1/preview.jpg", "")],
                   link="https://www.csbsju.edu/news/alum-drawings/")]
    check([(c["url"], c["from"], c["page"]) for c in from_posts({"source_url": "https://www.facebook.com/csbsju/posts/pfbidART",
                                                                  "events": []}, shared, share=lambda u: "https://www.csbsju.edu/art.jpg")][0]
          == ("https://www.csbsju.edu/art.jpg", "page", "https://www.csbsju.edu/news/alum-drawings/"),
          "a post that shares a story takes the story's share picture first")
    check([c["url"] for c in from_posts(g, rows, share=lambda u: 1 / 0)][0] == "https://x.fbcdn.net/flyer.jpg",
          "a post with no link reads no other page")
    check(sorted([{"timestamp": 1761800000}, {"timestamp": "2026-10-31T01:00:00.000Z"}], key=posted, reverse=True)[0]
          == {"timestamp": "2026-10-31T01:00:00.000Z"}, "Facebook's seconds and Instagram's times sort together")

    events = [{"id": f"id{i}", "title": t, "event_date": "2026-11-05", "source_url": u, "source_name": "Prep"}
              for i, (t, u) in enumerate([("Yoga", "https://www.facebook.com/prep/posts/pfbidPLAY"),
                                          ("Yoga", "https://www.facebook.com/prep/posts/pfbidPLAY"),
                                          ("Reflection", "https://my.csbsju.edu/public/events/4758895"),
                                          ("Give to the Max", "https://www.givemn.org/organization/Grey-Face-Rescue")])]
    gs = groups_of(events)
    check([len(x["events"]) for x in gs] == [2, 1, 1], "three dates of one class share one block")
    for i, x in enumerate(gs, 1):
        x["key"] = f"e{i}"
    candidates(gs, rows, {"4758895": "https://storage.googleapis.com/art.jpg"}, share=lambda u: "https://givemn.org/og.jpg")
    check([c["from"] for c in gs[1]["cands"]] == ["listing"] and gs[2]["cands"][0]["url"] == "https://givemn.org/og.jpg",
          "a campus listing's banner, a page's share picture")

    # BP app event-photos 20 (Gingerbread Architecture, 2026-11-15): its ticket page set no share picture, and its
    # flyer was the cover of the museum's Facebook event, found beside that listing.
    fb_event = lambda n, host, cover: {"_task": "bp-weekly-sat-search", "url": f"https://www.facebook.com/events/{n}/",
                                       "imageUrl": cover, "imageCaption": "May be an image of text",
                                       "organizators": [{"name": host, "url": f"https://www.facebook.com/{host}/"}]}
    erows = rows + [fb_event("111", "Prep", "https://x.fbcdn.net/cover.jpg"), fb_event("222", "Museum", "https://x.fbcdn.net/ginger.jpg")]
    got = from_posts({"source_url": "https://www.facebook.com/events/111/", "events": []}, erows)
    check(owner(erows[-1]) == "museum" and owner({}) == ""
          and [(c["url"].rsplit("/", 1)[1], c["from"]) for c in got] == [("cover.jpg", "post"), ("flyer.jpg", "other post"),
                                                                        ("cast.jpg", "other post"), ("menu.jpg", "other post")],
          "a Facebook event is its host's: its cover, then that host's own posts, never another host's event")
    lone = [{"_task": "bp-weekly-sat-search", "url": f"https://www.facebook.com/events/{n}/", "imageUrl": f"https://x.fbcdn.net/{n}.jpg"}
            for n in ("333", "444")]
    check([c["url"] for c in from_posts({"source_url": "https://www.facebook.com/events/333/", "events": []}, lone)]
          == ["https://x.fbcdn.net/333.jpg"], "a row that names no owner takes no other row's pictures")
    site = [{"title": "Gingerbread Architecture", "source_url": "https://museum.example/event-1", "events": [],
             "also": [["https://www.facebook.com/events/222/", "Museum"], ["https://www.facebook.com/events/222", "Town search"],
                      ["https://www.facebook.com/events/999/", "Museum"]]},
            {"title": "Wreath Workshop", "source_url": "https://farm.example/events/", "events": []},
            {"title": "Centerpiece Workshop", "source_url": "https://farm.example/events/", "events": []},
            {"title": "Fall Play", "source_url": "https://www.facebook.com/events/111/", "events": [],
             "also": [["https://www.facebook.com/events/111", "Prep"]]}]
    pages = {"https://museum.example/event-1": ([("https://museum.example/house.jpg", "Stearns House")],
                                                "Museum - Gingerbread Architecture: The Sweet Elements of Design"),
             "https://farm.example/events/": ([("https://farm.example/wreath.jpg", "")], "Events for November – Farm")}
    reads = []
    candidates(site, erows, {}, share=lambda u: None, read=lambda u: reads.append(u) or pages[u])
    check([(c["url"], c["from"], c.get("by")) for c in site[0]["cands"]]
          == [("https://museum.example/house.jpg", "page", None), ("https://x.fbcdn.net/ginger.jpg", "post", "Museum")],
          "a page with no share picture that names the Event gives its own photos; the host's Facebook event found beside "
          "it gives its cover once, credited to the host; one no run read gives none")
    check(site[1]["cands"] == [] and site[2]["cands"] == [] and reads.count("https://farm.example/events/") == 1
          and own_page_photos(site[0], read=lambda u: 1 / 0) == [],
          "a list of events gives none (its photos are other Events') and is read once, nor does a page that won't read")
    check([c["url"] for c in site[3]["cands"]].count("https://x.fbcdn.net/cover.jpg") == 1,
          "an Event listed from its Facebook event takes the cover once")

    with tempfile.TemporaryDirectory() as tmp:
        folder, out = Path(tmp) / "sheets", Path(tmp) / "out"
        folder.mkdir()
        sizes = {"flyer": (1536, 2048), "cast": (1206, 1608), "menu": (1080, 1350), "art": (4568, 3000), "og": (300, 300)}

        def grab(c, dest):
            name = next(k for k in sizes if k in c["url"])
            Image.effect_noise(sizes[name], 60 + 10 * list(sizes).index(name)).convert("RGB").save(dest)
            return sizes[name]
        failed = download(gs, folder, grab)
        check(not failed and [c["n"] for c in gs[0]["cands"]] == [1, 2, 3] and gs[2]["cands"] == [],
              f"each picture downloaded once and numbered; one under {MIN_WIDTH} px dropped")
        check(sheets(gs, folder) == 1 and (folder / "sheet-1.png").exists(), "one sheet for three blocks")
        batch = (folder / "batch-1.txt").read_text()
        check('"pick": "c2", "from": "other post"' in batch and '"event": "e3"' not in batch, "the batch names each picture and its source; a block with none isn't shown")
        check('"words": "Our cast at last spring\'s musical"' in batch, "a post's picture comes with its post's words, the picker's caption")
        check(not any(k in batch for k in ('"file_name"', '"page_title"', '"page_says"')),
              "area-news 08: an Event's line is as before: no page words, no file name")

        picks = plan([{"event": "e1", "pick": "c2", "shows": "The cast on stage"}, {"event": "e1", "pick": "c1"},
                      {"event": "e2", "pick": "c9"}, {"event": "e9", "pick": "c1"}, "unreadable line: x"], gs)
        check(list(picks) == ["e1"] and picks["e1"][0]["n"] == 2 and picks["e1"][1:] == ("The cast on stage", False),
              "only a block laid out, once, and only one of its own pictures")
        own, other = (next(f"c{c['n']}" for c in gs[0]["cands"] if c["from"] == w) for w in ("post", "other post"))
        flyers = plan([{"event": "e1", "pick": own, "flyer": True}], gs), plan([{"event": "e1", "pick": other, "flyer": True}], gs)
        check(flyers[0]["e1"][2] is True and flyers[1]["e1"][2] is True,
              "a flyer from the Event's own post, or from another post of the place (Jesse, 2026-11-03)")

        sg = [{"key": "s1", "title": "Show", "events": gs[0]["events"],
               "cands": [{"url": f"https://x/{n}.jpg", "page": "https://apollo.example/show", "from": "page", "about": ""}
                         for n in ("poster", "speck")]}]

        def sgrab(c, dest):
            size = (379, 494) if "poster" in c["url"] else (300, 300)
            Image.effect_noise(size, 70).convert("RGB").save(dest)
            return size
        download(sg, folder, sgrab, n=500)
        check([(c["url"], c.get("small")) for c in sg[0]["cands"]] == [("https://x/poster.jpg", True)],
              f"a picture from {SMALLEST} to {MIN_WIDTH} px stays, marked small; a smaller one doesn't")
        check(not plan([{"event": "s1", "pick": "c501"}], sg) and plan([{"event": "s1", "pick": "c501", "flyer": True}], sg)["s1"][2],
              "a small picture runs only as a flyer")
        poster, big = sg[0]["cands"][0], gs[0]["cands"][0]
        check(image_of(poster, clear=lambda im: im.resize((im.width * 4, im.height * 4))).width == 379 * 4
              and image_of(big, clear=lambda im: 1 / 0).width == big["w"] and image_of(poster, clear=lambda im: None) is None,
              "a small flyer runs sharpened, any other picture as it came; with no sharpener, none")
        check(image_of(poster, clear=lambda im: 1 / 0) is None, "a flyer the model fails on is none, and keep goes on")
        art = Image.effect_noise((1600, 1200), 50).convert("RGB")
        tg = [{"key": "t1", "title": "Talk", "events": gs[0]["events"],
               "cands": [{"url": f"https://x/{n}.jpg", "page": "https://hall.example/talk", "from": "page", "about": ""}
                         for n in ("copy", "s1", "s2", "s3", "orig")]}]

        def tgrab(c, dest):
            name = c["url"].rsplit("/", 1)[1][:-4]
            im = (art.resize((600, 450)) if name == "copy" else art if name == "orig"
                  else Image.effect_noise((500, 700), 20 + 10 * int(name[1])).convert("RGB"))
            im.save(dest)
            return im.size
        download(tg, folder, tgrab, n=600, most=1)
        check([(c["url"].rsplit("/", 1)[1], c["w"]) for c in tg[0]["cands"]] == [("orig.jpg", 1600), ("s1.jpg", 500)],
              f"a small copy listed first gives way to its original, which small ones ahead of it don't crowd out of "
              f"`most`; {SMALL_MOST} small ones at most")

        (folder / "events.json").write_text(json.dumps(gs))
        (out / "photos").mkdir(parents=True)
        for f in folder.iterdir():
            (out / "photos" / f.name).write_bytes(f.read_bytes())
        (out / "photos" / "events.json").write_text(json.dumps(gs).replace(str(folder), str(out / "photos")))
        (out / "event_photos.jsonl").write_text('{"event": "e1", "pick": "c2", "shows": "The cast on stage"}\n')

        import place_photos
        fake = place_photos.Unsent("https://db.example")
        line = keep(out, db=fake, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        put = [p for m, p, b in fake.calls if m == "PUT"]
        rows_in = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        check(len(put) == 1 and put[0].startswith(f"places/{TOWN}/events/event-") and [r["event_id"] for r in rows_in] == ["id0", "id1"]
              and all(r["kind"] == "event" and r["credit"] == "Prep" and r["description"] == "The cast on stage"
                      and r["source_url"] == "https://www.facebook.com/prep/posts/pfbidCAST" for r in rows_in),
              "one upload, a row for each of the post's Events, credited to the place, linking the post it came from")
        check(sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH") == ["id0", "id1", "id2", "id3"],
              "every Event laid out is marked looked at, found or not")
        check(line.startswith("[photos] 2 of 4 new Events got a photo of their own (0 from their own post or page, 2 from")
              and "none for 2: Reflection; Give to the Max" in line, f"the line says what it did: {line}")
        fake = place_photos.Unsent("https://db.example")
        again = keep(out, db=fake, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        check(fake.calls == [] and again == line, "keep run again saves nothing twice, and says the same")
        (out / "photos" / "kept.json").unlink()

        class Stops(place_photos.Unsent):  # the routine stopped at the mark of the picked block's second Event
            def rest(self, method, path, body=None, prefer=None):
                if path == "club_events?id=eq.id1":
                    raise KeyboardInterrupt
                return super().rest(method, path, body, prefer)
        fake, rest = Stops("https://db.example"), place_photos.Unsent("https://db.example")
        try:
            keep(out, db=fake, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        except KeyboardInterrupt:
            pass
        keep(out, db=rest, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        check(sum(m == "PUT" for m, p, b in fake.calls) == 1 and not any(m != "PATCH" for m, p, b in rest.calls)
              and [p.split("=eq.")[1] for m, p, b in rest.calls] == ["id1", "id2", "id3"],
              "keep stopped inside a picked block goes on from there: its photo isn't sent again, and the marks left are made")
        (out / "photos" / "kept.json").unlink()
        answers = (out / "event_photos.jsonl").read_text()
        (out / "event_photos.jsonl").write_text("")  # keep run before the helpers' lines are in
        early, late_ = place_photos.Unsent("https://db.example"), place_photos.Unsent("https://db.example")
        keep(out, db=early, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        (out / "event_photos.jsonl").write_text(answers)
        said = keep(out, db=late_, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        check(not any(m == "PUT" for m, p, b in early.calls) and [m for m, p, b in late_.calls] == ["PUT", "POST"] and said == line,
              "lines that come after a keep are still saved, and only they are; the line says so")
        (out / "photos" / "kept.json").unlink()

        class Taken(place_photos.Unsent):  # the database already has this photo: an earlier run's save got through
            def rest(self, method, path, body=None, prefer=None):
                if path == "place_photos":
                    raise DbError(method, path, self.status, "duplicate key value")
                return super().rest(method, path, body, prefer)
        fake = Taken("https://db.example")
        fake.status = 409
        keep(out, db=fake, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
        check(sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH") == ["id0", "id1", "id2", "id3"],
              "an Event that already has its one live photo doesn't stop the blocks after it")
        (out / "photos" / "kept.json").unlink()
        fake = Taken("https://db.example")
        fake.status = 500
        try:
            keep(out, db=fake, now=datetime(2026, 10, 31, 11, tzinfo=timezone.utc))
            check(False, "a save the database refuses for any other reason stops keep")
        except DbError:
            check(True, "a save the database refuses for any other reason stops keep")
        (out / "photos" / "kept.json").unlink(missing_ok=True)
        (out / "event_photos.jsonl").write_text(json.dumps({"event": "e1", "pick": own, "flyer": True}) + "\n")
        fake = place_photos.Unsent("https://db.example")
        keep(out, db=fake, now=datetime(2026, 11, 2, 11, tzinfo=timezone.utc))
        check({r["kind"] for m, p, b in fake.calls if p == "place_photos" for r in b} == {"flyer"}, "a flyer is saved as kind flyer")
        dry = keep(out, dry_run=True)
        check("dry run" in dry, "a dry run writes nothing")
        (out / "photos" / "kept.json").unlink(missing_ok=True)
        laid_out = (out / "photos" / "events.json").read_text()
        ev = json.loads(laid_out)
        for c in ev[0]["cands"]:
            c["small"] = True
        (out / "photos" / "events.json").write_text(json.dumps(ev))
        real, fake = globals()["image_of"], place_photos.Unsent("https://db.example")
        globals()["image_of"] = lambda c, clear=None: None
        try:
            said = keep(out, db=fake, now=datetime(2026, 11, 2, 11, tzinfo=timezone.utc))
        finally:
            globals()["image_of"] = real
            (out / "photos" / "events.json").write_text(laid_out)
        check(not any(p == "place_photos" for m, p, b in fake.calls)
              and sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH") == ["id2", "id3"]
              and f"none for 3: {ev[0]['title']}" in said,
              f"a small flyer not sharpened saves nothing, leaves its Events unmarked for the next run, and isn't counted: {said}")

        class Found(place_photos.Unsent):  # the new Events, as the database answers; no new News
            def rest(self, method, path, body=None, prefer=None):
                self.calls.append((method, path, body))
                return ([dict(e) for e in events] if path.startswith("club_events") else []) if method == "GET" else None
        fake = Found("https://db.example")
        laid_out = lambda: {f.name for f in (out / "photos").iterdir()}
        (out / "photos" / "kept.json").write_text("[]")
        lay_out = lambda: prepare(out, now=datetime(2026, 11, 3, tzinfo=timezone.utc), db=fake, rows=rows, banners={"4758895": "https://storage.googleapis.com/art.jpg"},
                                  share=lambda u: "https://givemn.org/og.jpg", grab=grab)
        first = lay_out()
        check([len(g["events"]) for g in first] == [2, 1, 1] and "kept.json" not in laid_out() and "events.json" in laid_out()
              and all(m == "GET" for m, p, b in fake.calls), "prepare alone lays the sheets out, writes nothing, and clears the last keep's memory")
        before = (out / "photos" / "events.json").read_text()
        lay_out()
        check((out / "photos" / "events.json").read_text() == before, "prepare run again lays out the same")

        # dig-deeper 20: a photo a person kept for a title follows to its new dates
        sheehan = {"id": 624, "event_id": "old", "url": "https://db.example/sheehan.webp", "kind": "event", "town": TOWN,
                   "source_url": "https://www.csbsju.edu/news/x", "width": 1102, "height": 1600, "proposed_by": None,
                   "description": "Sheehan's drawing"}

        class Follows(place_photos.Unsent):  # Reflection's new date, and its earlier date with Jesse's kept photo
            def rest(self, method, path, body=None, prefer=None):
                self.calls.append((method, path, body))
                if method != "GET":
                    return None
                if path.startswith("club_events?select=id,title,place_entry_id"):
                    return [{"id": "old", "title": "Reflection", "place_entry_id": "arts"}]
                if path.startswith("place_photos"):
                    return [sheehan]
                if path.startswith(("board_items", "event_mentions")):
                    return []
                return [dict(e, place_entry_id="arts") if e["title"] == "Reflection" else dict(e) for e in events]
        laid = prepare(out, now=datetime(2026, 11, 3, tzinfo=timezone.utc), db=Follows("https://db.example"), rows=rows,
                       banners={}, share=lambda u: "https://givemn.org/og.jpg", grab=grab)
        follow_file = json.loads((out / "photos" / "follow.json").read_text())
        check([g["title"] for g in laid] == ["Yoga", "Give to the Max"] and [f["event"]["id"] for f in follow_file] == ["id2"],
              "an Event whose title has a kept photo at its place isn't laid out: it follows that photo")
        (out / "event_photos.jsonl").write_text('{"event": "e1", "pick": "c2", "shows": "The cast on stage"}\n')
        fake = place_photos.Unsent("https://db.example")
        said = keep(out, db=fake, now=datetime(2026, 11, 3, 11, tzinfo=timezone.utc))
        copy = [r for m, p, b in fake.calls if p == "place_photos" for r in b if r["event_id"] == "id2"]
        check(len(copy) == 1 and copy[0]["url"] == sheehan["url"] and copy[0]["entry_id"] == "arts" and copy[0]["status"] == "live"
              and copy[0]["description"] == "Sheehan's drawing" and "id" not in copy[0] and copy[0]["proposed_by"] == FOLLOW
              and sum(m == "PUT" for m, p, b in fake.calls) == 1,
              "keep gives it a live row of the same picture, filed under its place and marked a copy, nothing uploaded again for it")
        check("id2" in [p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH"]
              and said.startswith("[photos] 3 of 4 new Events got a photo of their own (1 the one kept for their title, "),
              f"it is marked looked at, and the line counts it: {said}")

        class NoNews(Found):  # the News can't be read (a database without photo_checked_at): the Events still are
            def rest(self, method, path, body=None, prefer=None):
                if path.startswith("board_items"):
                    raise DbError(method, path, 400, "column board_items.photo_checked_at does not exist")
                return super().rest(method, path, body, prefer)
        laid = prepare(out, now=datetime(2026, 11, 3, tzinfo=timezone.utc), db=NoNews("https://db.example"), rows=rows,
                       banners={"4758895": "https://storage.googleapis.com/art.jpg"}, share=lambda u: "https://givemn.org/og.jpg", grab=grab)
        check([len(g["events"]) for g in laid] == [2, 1, 1], "a failed News read still lays every Event out")

        class Refused(Follows):  # the kept photos can't be read: every Event is laid out, as before this step
            def rest(self, method, path, body=None, prefer=None):
                if path.startswith("club_events?select=id,title,place_entry_id"):
                    raise DbError(method, path, 414, "URI too long")
                return super().rest(method, path, body, prefer)
        laid = prepare(out, now=datetime(2026, 11, 3, tzinfo=timezone.utc), db=Refused("https://db.example"), rows=rows,
                       banners={}, share=lambda u: "https://givemn.org/og.jpg", grab=grab)
        check([len(g["events"]) for g in laid] == [2, 1, 1] and json.loads((out / "photos" / "follow.json").read_text()) == [],
              "a failed read of kept photos lays every Event out as before, and nothing follows")

    # town-feed 53: a News found in a post gets its own post's photo.
    paths = []
    todo_news(type("Db", (), {"rest": lambda self, m, p, *a, **k: paths.append(p) or []})(), datetime(2026, 11, 8, tzinfo=timezone.utc))
    check(paths[0].startswith("board_items?") and "status=eq.published" in paths[0] and "photo_checked_at=is.null" in paths[0]
          and "source_url=match." in paths[0] and "created_at=gte.2026-10-31" in paths[0],
          "News asked for: published, found in a post, never looked at, within the 8 days Apify's runs can be read again")
    check("newsroom=is.true" in paths[1] and "or=(status.in.(published,community),and(status.eq.staging,town.not.is.null))" in paths[1]
          and "photo_checked_at=is.null" in paths[1],
          "area-news 03: a Newsroom's story page too, an Area news waiting for its level included")
    answers = iter([[{"id": "p1", "source_url": "https://www.facebook.com/cityofstjoseph/posts/1"}],
                    [{"id": "p1", "source_url": "https://www.facebook.com/cityofstjoseph/posts/1"},
                     {"id": "p2", "source_url": "https://www.facebook.com/cityofstjoseph/posts/2"},
                     {"id": "w1", "source_url": "https://wjon.com/story/"},
                     {"id": "h1", "source_url": "https://www.stearnscountymn.gov/"}]])
    got = todo_news(type("Db", (), {"rest": lambda self, m, p, *a, **k: next(answers)})(), datetime(2026, 12, 24, tzinfo=timezone.utc))
    check([n["id"] for n in got] == ["p1", "w1"], "each News once; a Newsroom's post goes by the post rule, its story page by its share picture, a home page not at all")
    wg = news_groups([{"id": "w1", "title": "Library opens", "source_url": "https://www.csbsjurecord.com/library/"}])
    candidates(wg, [], {}, share=lambda u: "https://www.csbsjurecord.com/wp-content/uploads/2026/11/DSC_9046-600x380.jpg")
    check([c["url"].rsplit("/", 1)[1] for c in wg[0]["cands"]] == ["DSC_9046.jpg", "DSC_9046-600x380.jpg"]
          and {c["from"] for c in wg[0]["cands"]} == {"page"},
          "a story page offers its share picture, its full-size file first (The Record's 600 px copies)")
    kg = news_groups([{"id": "k1", "title": "House fire in St. Joe", "source_url": "https://www.kvsc.org/fire/"}])
    candidates(kg, [], {}, share=lambda u: None, read=lambda u: ([("https://www.kvsc.org/fire.jpg", "")], "Cause of St. Joseph house fire under investigation"))
    check([c["url"] for c in kg[0]["cands"]] == ["https://www.kvsc.org/fire.jpg"],
          "a story page with no share picture offers its own photos, whatever our short title says (KVSC)")
    check((kg[0]["page_title"], kg[0]["page_says"]) == ("Cause of St. Joseph house fire under investigation", ""),
          "area-news 08: a story page that sets no og:title gives its <title> (KVSC)")
    check(file_name("https://townsquare.media/site/70/files/2026/12/attachment-2026-vs-concordia-8-2.jpg?w=1200&q=75&format=natural")
          == "attachment-2026-vs-concordia-8-2.jpg"
          and file_name("https://cdn.forumcomm.com/dims4/default/04e1def/resize/1599x1066!/quality/90/?url=https%3A%2F%2Fx%2Fa.jpg") == "",
          "area-news 08: a picture's file name, its query string cut off; none when the address ends in a folder")
    story = "https://wjon.example/st-johns-football-all-americans/"
    game = "https://townsquare.media/site/70/files/2026/12/attachment-2026-vs-concordia-8-2.jpg?w=1200&q=75&format=natural"
    words = ("St. Johns Football Lands 5 All Americans", "Five St. Johns football players earned All-American honors.")
    reads = []
    get = lambda u: reads.append(u) or (200, f'<meta property="og:title" content="{words[0]}"/><meta property="og:description" '
                                             f'content="Five St. Johns  football players earned All-American honors."/>'
                                             f'<meta property="og:image" content="{game.replace("&", "&amp;")}"/>')
    check(share_picture(story, get) == game and story_words[story] == words and reads == [story],
          "area-news 08: one read of a story page gives its share picture and keeps its own title and description")
    jg = news_groups([{"id": "j1", "title": "Five Johnnies earn All-American", "source_name": "WJON", "source_url": story}])
    je = [{"source_url": story, "title": "x", "events": [{}], "key": "e1"}]
    candidates(jg + je, [], {}, share=lambda u: share_picture(u, get))
    check((jg[0]["page_title"], jg[0]["page_says"]) == words and "page_title" not in je[0] and "page_says" not in je[0],
          "area-news 08: a News's block carries its story page's words; an Event's block doesn't")
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        download(jg, out / "photos", lambda c, dest: Image.effect_noise((1200, 800), 60).convert("RGB").save(dest) or (1200, 800))
        sheets(jg, out / "photos")
        said = json.loads((out / "photos" / "batch-1.txt").read_text().splitlines()[2])
        check((said["page_title"], said["page_says"], said["about"]) == (*words, "")
              and said["pictures"] == [{"pick": "c1", "from": "page", "meta_says": "", "file_name": "attachment-2026-vs-concordia-8-2.jpg"}],
              "area-news 08: an outlet News's line carries its story page's title and description, and its picture's file name")
    merch = {"id": "news1", "title": "New Joetown merch", "blurb": "Fresh Joetown tees", "source_name": "JoeTown",
             "source_url": "https://www.instagram.com/p/MERCH/", "place_entry_id": "joetown"}
    ig = lambda code, pics: {"_task": "bp-busy-instagram", "url": f"https://www.instagram.com/p/{code}/", "shortCode": code,
                             "ownerUsername": "joetownmn", "displayUrl": pics[0], "childPosts": [{"displayUrl": u} for u in pics[1:]]}
    igrows = [ig("MERCH", ["https://x.cdninstagram.com/group.jpg", "https://x.cdninstagram.com/tee.jpg",
                           "https://x.cdninstagram.com/small.jpg"]),
              ig("OTHER", ["https://x.cdninstagram.com/other.jpg"])]
    ng = news_groups([merch])
    candidates(ng, igrows, {}, share=lambda u: 1 / 0)
    check(ng[0]["key"] == "n1" and [c["url"].rsplit("/", 1)[1] for c in ng[0]["cands"]] == ["group.jpg", "tee.jpg", "small.jpg"]
          and {c["from"] for c in ng[0]["cands"]} == {"post"}, "a News takes only its own post's pictures, never its place's other posts")
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        nsizes = {"group": (720, 960), "tee": (1365, 1820), "small": (640, 800)}

        def ngrab(c, dest):
            name = next(k for k in nsizes if k in c["url"])
            Image.effect_noise(nsizes[name], 50 + 20 * list(nsizes).index(name)).convert("RGB").save(dest)
            return nsizes[name]
        check(not download(ng, out / "photos", ngrab) and [c["url"].rsplit("/", 1)[1] for c in ng[0]["cands"]] == ["group.jpg", "tee.jpg"],
              f"a News keeps a picture down to {NEWS_MIN_WIDTH} px wide (Jesse's 720 px group shot); an Event's floor stays {MIN_WIDTH}")
        # news 07: a Newsroom story's own picture runs smaller, as its site has no bigger one; a post's keeps its floor
        knsi = news_groups([{**merch, "source_url": "https://knsiradio.com/2026/12/31/metro-bus/"}])
        nsizes |= {"bus": (630, 420), "icon": (300, 200)}
        knsi[0]["cands"] = [{"url": f"https://knsiradio.com/{n}.jpg", "about": "", "from": "page", "page": knsi[0]["source_url"]}
                            for n in ("bus", "icon")]
        check(not download(knsi, out / "story", ngrab) and [c["url"].rsplit("/", 1)[1] for c in knsi[0]["cands"]] == ["bus.jpg"],
              f"a Newsroom story keeps its own page's picture down to {STORY_MIN_WIDTH} px wide (KNSI's are 630)")
        Image.effect_noise((1080, 1920), 60).convert("RGB").save(out / "tall.png")
        tall = [{"title": "A reel's cover", "news": True, "cands": [
            {"url": (out / "tall.png").as_uri(), "page": "https://www.instagram.com/reel/DhB1/"}]}]
        check(not download(tall, out / "photos", n=700) and [(c["w"], c["h"]) for c in tall[0]["cands"]] == [(1080, 1920)],
              "a post's tall picture keeps its full 1080 px width (882 at the reading model's size, BP app event-photos 42)")
        sheets(ng, out / "photos")
        said = json.loads((out / "photos" / "batch-1.txt").read_text().splitlines()[2])
        check(said["event"] == "n1" and said["news"] is True and said["host"] == "JoeTown" and "date" not in said,
              "the batch marks a News as one, with its words and no date")
        check(set(said) == {"event", "title", "news", "host", "about", "pictures"}
              and all(set(p) == {"pick", "from", "meta_says"} for p in said["pictures"]),
              "area-news 08: a post's News line is as before: no page words, no file name")
        check(plan([{"event": "n1", "pick": "c1", "flyer": True}], ng)["n1"][2] is True
              and list(plan([{"event": "n1", "pick": "c1", "shows": "Four friends in the new tees"}], ng)) == ["n1"],
              "a News takes a real photo, else its own flyer (Jesse, 2026-11-08: \"never a flyer\" allow)")
        (out / "photos" / "events.json").write_text(json.dumps(ng))
        (out / "event_photos.jsonl").write_text('{"event": "n1", "pick": "c1", "shows": "Four friends in the new tees"}\n')
        fake = place_photos.Unsent("https://db.example")
        said = keep(out, db=fake, now=datetime(2026, 11, 8, 11, tzinfo=timezone.utc))
        put = [p for m, p, b in fake.calls if m == "PUT"]
        sent = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        check(len(put) == 2 and put[0].startswith(f"places/{TOWN}/news/news-") and len(sent) == 2
              and {k: sent[0].get(k) for k in ("news_id", "event_id", "entry_id", "kind", "credit", "description", "source_url",
                                               "position", "whole")}
              == {"news_id": "news1", "event_id": None, "entry_id": "joetown", "kind": "news", "credit": "JoeTown",
                  "description": "Four friends in the new tees", "source_url": "https://www.instagram.com/p/MERCH/",
                  "position": None, "whole": None},
              "keep saves a News's pick as its own kind, tied to the News, credited to its place, linking its post")
        check({k: sent[1].get(k) for k in ("news_id", "kind", "position", "description", "whole")}
              == {"news_id": "news1", "kind": "news", "position": 1, "description": None, "whole": None},
              "town-feed 77: the post's other picture follows the pick at position 1")
        check([(m, p) for m, p, b in fake.calls if m == "PATCH"] == [("PATCH", "board_items?id=eq.news1")]
              and said.endswith("; 1 of 1 new News got their own photo"),
              f"the News is marked looked at, and the line counts it: {said}")
        # town-feed 77: a flyer pick leads, marked whole, and the post's other pictures follow in the post's order;
        # one an earlier run saved (409) skips only itself.
        (out / "event_photos.jsonl").write_text('{"event": "n1", "pick": "c2", "flyer": true, "shows": "Tee sale graphic"}\n')

        class Saved(place_photos.Unsent):
            def rest(self, method, path, body=None, prefer=None):
                if method == "POST" and path == "place_photos" and body and body[0].get("position") == 1:
                    self.calls.append((method, path, body))
                    raise DbError(method, path, 409, "duplicate key value violates unique constraint place_photos_one_per_news")
                return super().rest(method, path, body, prefer)
        fake = Saved("https://db.example")
        (out / "photos" / "kept.json").unlink()  # a fresh run's, as prepare leaves it
        keep(out, db=fake, now=datetime(2026, 11, 8, 11, tzinfo=timezone.utc))
        sent = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        check([(r.get("position"), r.get("whole"), r.get("description")) for r in sent]
              == [(None, True, "Tee sale graphic"), (1, None, None)]
              and [m for m, p, b in fake.calls if m == "PATCH"] == ["PATCH"],
              "town-feed 77: a flyer pick leads marked whole, the group shot follows; a 409 skips only itself")
        # event-photos 40: the stories job saves a News with its post's first picture, so that one shows already (Trey Feeney,
        # 2026-12-31: the same poster twice): the pick and the others go after it, each picture once.
        (out / "event_photos.jsonl").write_text('{"event": "n1", "pick": "c2", "shows": "A tee"}\n')

        class Shown(place_photos.Unsent):
            def rest(self, method, path, body=None, prefer=None):
                if method == "GET" and path.startswith("place_photos?") and "news_id=eq.news1" in path:
                    return [{"url": "https://db.example/live.webp", "position": 0}]
                return super().rest(method, path, body, prefer)

        def live_copy(url, dest):  # the picture it shows, another size than the post's
            Image.open(ng[0]["cands"][0]["file"]).resize((1200, 1600)).save(dest)

        def rows_kept(grab):
            fake = Shown("https://db.example")
            (out / "photos" / "kept.json").unlink()
            keep(out, db=fake, now=datetime(2026, 12, 31, 11, tzinfo=timezone.utc), grab=grab)
            return ([(r.get("position"), r.get("description")) for m, p, b in fake.calls if p == "place_photos" for r in b],
                    [p for m, p, b in fake.calls if m == "PATCH"])
        got = rows_kept(live_copy)
        check(got == ([(1, "A tee")], ["board_items?id=eq.news1"]),
              f"event-photos 40: a picture the News shows already is not added again, and its pick goes after it: {got}")
        got = rows_kept(lambda url, dest: 1 / 0)
        check(got == ([], ["board_items?id=eq.news1"]),
              f"event-photos 40: a News whose shown picture can't be read gets no more, never the same one twice: {got}")
    # town-feed 77: a News reads up to NEWS_PICTURES of its post, an Event still social.PICTURES; its sheet shows the first
    # social.PICTURES only.
    many = [f"https://x.cdninstagram.com/slide{i}.jpg" for i in range(12)]
    ng = news_groups([{**merch, "source_url": "https://www.instagram.com/p/MANY/"}])
    candidates(ng, [ig("MANY", many)], {}, share=lambda u: 1 / 0)
    eg = [{"source_url": "https://www.instagram.com/p/MANY/", "title": "x", "events": [{}], "key": "e1"}]
    candidates(eg, [ig("MANY", many)], {}, share=lambda u: 1 / 0)
    check(len(ng[0]["cands"]) == NEWS_PICTURES and len([c for c in eg[0]["cands"] if c["from"] == "post"]) == social.PICTURES,
          f"a News reads {NEWS_PICTURES} of its post's pictures, an Event {social.PICTURES}")
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        check(not download(ng, out / "photos", lambda c, dest: Image.effect_noise((800, 1000), 40 + int(c["url"][-5:-4], 16) * 3)
                                                                    .convert("RGB").save(dest) or (800, 1000))
              and len(ng[0]["cands"]) == NEWS_PICTURES, "every picture downloads for the News")
        sheets(ng, out / "photos")
        said = json.loads((out / "photos" / "batch-1.txt").read_text().splitlines()[2])
        check(len(said["pictures"]) == social.PICTURES and Image.open(out / "photos" / "sheet-1.png").width == social.PICTURES * TILE + 20,
              "the helper's sheet shows a News's first 3 only")

    # dig-deeper 22: the daily dig's free rungs
    named = {"event": "d1", "pages": [{"from": "news", "url": "https://thenewsleaders.com/choir"},
                                      {"from": "name", "url": "https://hayes.example/bio"},
                                      {"from": "site", "url": "https://csbsju.edu/poetry"},
                                      {"from": "name", "url": "https://hayes.example/bio"},
                                      {"from": "name", "url": "https://poets.example/hayes"},
                                      {"from": "name", "url": "https://third.example/x"},
                                      {"from": "name", "url": "https://www.gettyimages.com/photos/hayes"},
                                      {"from": "news", "url": "https://www.facebook.com/csbsju/posts/1"},
                                      {"from": "other", "url": "https://x.example"}, "a line", {"from": "site", "url": "ftp://x"}]}
    check([(p["from"], p["page"]) for p in pages_of(named)]
          == [("name", "https://hayes.example/bio"), ("name", "https://poets.example/hayes"), ("site", "https://csbsju.edu/poetry"),
              ("news", "https://thenewsleaders.com/choir")],
          f"a finder's pages go by rung, name then site then news, {PER_RUNG} a rung, each once, no stock and no Facebook")
    check(all(NOT_OURS.search(u) for u in ("https://lh3.googleusercontent.com/p/x", "https://media.gettyimages.com/x.jpg",
                                           "https://upload.wikimedia.org/x.jpg", "https://scontent.fbcdn.net/x.jpg"))
          and not any(NOT_OURS.search(u) for u in ("https://storage.googleapis.com/csbsju/a.jpg", "https://thenewsleaders.com/wp/a.jpg")),
          "stock, Google's copies, Commons and Facebook are never the dig's; a college's own storage is")

    import place_photos
    dug = [{"id": "b1", "title": "Terrance Hayes Reading", "event_date": "2026-11-12", "location": "Gorecki Center",
            "source_name": "CSB SJU", "source_url": "https://my.csbsju.edu/public/events/1", "place_entry_id": "csb",
            "description": "Poet Terrance Hayes reads."},
           {"id": "b2", "title": "Liver Fry", "event_date": "2026-11-14", "source_name": "Sal's", "source_url": "https://sals.example"},
           {"id": "b3", "title": "Liver Fry", "event_date": "2026-11-21", "source_name": "Sal's", "source_url": "https://sals.example/2"},
           {"id": "b4", "title": "Boys Hockey vs Sartell", "event_date": "2026-11-14", "sport": "hockey", "category": "watch_sports"},
           {"id": "b5", "title": "Choir Concert", "event_date": "2026-11-15", "source_name": "Apollo", "source_url": "https://apollo.example"},
           {"id": "b6", "title": "Pilates", "event_date": "2026-11-16", "source_name": "Studio", "source_url": "https://studio.example"},
           {"id": "b7", "title": "Has a photo", "event_date": "2026-11-16", "source_name": "Studio", "source_url": "https://studio.example/2"}]

    class Bare(place_photos.Unsent):  # the database's Events looked at lately, and the one that has a photo
        def rest(self, method, path, body=None, prefer=None):
            self.calls.append((method, path, body))
            if path.startswith("club_events"):
                return [dict(e) for e in dug]
            return [{"event_id": "b7"}] if path.startswith("place_photos") else None
    fake = Bare("https://db.example")
    left = bare(fake, datetime(2026, 11, 7, 12, tzinfo=timezone.utc))
    check([e["id"] for e in left] == ["b1", "b2", "b3", "b5", "b6"] and "photo_dug_at=is.null" in fake.calls[0][1]
          and "photo_checked_at=gte." in fake.calls[0][1] and "kind=in.(event,flyer)" in fake.calls[1][1]
          and "b4" not in fake.calls[1][1],
          "bare: looked at lately, not dug, no live photo or flyer of its own, never a game")
    check(bare(type("Db", (), {"rest": lambda self, *a, **k: []})(), datetime(2026, 11, 7, tzinfo=timezone.utc)) == [],
          "no Event looked at: no photo read asked for")
    fake = Bare("https://db.example")
    sunday = datetime(2026, 11, 15, 12, tzinfo=timezone.utc)
    left = bare(fake, sunday, weekly=True)
    asked = fake.calls[0][1]
    check([e["id"] for e in left] == ["b1", "b2", "b3", "b5", "b6"] and "photo_checked_at" not in asked
          and quote("or(photo_dug_at.is.null,photo_dug_at.lt.2026-11-08T12:00:00+00:00)") in asked
          and "event_date=lt.2026-12-13" in asked and "order=event_date" in asked,
          "weekly: found whenever, not dug this week, the next four weeks, soonest first (the WinterWalk)")
    with __import__("tempfile").TemporaryDirectory() as t:
        quiet = type("Db", (), {"calls": [], "rest": lambda self, m, path, *a, **k: self.calls.append(path) or []})()
        dig(Path(t), now=sunday, db=quiet, sites={})
        dig(Path(t), now=sunday - timedelta(days=1), db=quiet, sites={})
        check("photo_checked_at" not in quiet.calls[0] and "photo_checked_at" in quiet.calls[1],
              "dig: Sunday is the weekly pass, Saturday the new Events only")

    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        (out / "dig").mkdir()
        (out / "dig" / "picks.jsonl").write_text("an old morning's line\n")
        groups = dig(out, now=datetime(2026, 11, 7, 12, tzinfo=timezone.utc), db=Bare("https://db.example"),
                     sites={"csb": ["https://www.csbsju.edu"]})
        first = [json.loads(x) for x in (out / "dig" / "find-1.txt").read_text().splitlines()]
        check([g["key"] for g in groups] == ["d1", "d2", "d3", "d4"] and len(first) == 4 and first[1]["dates"] == ["2026-11-14", "2026-11-21"]
              and first[0]["own_site"] == ["https://www.csbsju.edu"] and first[0]["about"] == "Poet Terrance Hayes reads."
              and not (out / "dig" / "picks.jsonl").exists(),
              "dig lays the bare Events out for the finders, one block per title at its place (a date on its own page too), with its "
              "dates and its place's own site, "
              "and clears the last morning's")
        (out / "dig" / "pages.jsonl").write_text("\n".join(json.dumps(x) for x in [
            {"event": "d1", "pages": [{"from": "news", "url": "https://news.example/hayes"},
                                      {"from": "name", "url": "https://hayes.example/bio", "why": "Hayes's own site"}]},
            {"event": "d2", "pages": [{"from": "site", "url": "https://sals.example/fry"}]},
            {"event": "d4", "pages": []}]) + "\n")
        bio = ('<html><head><title>Terrance Hayes &amp; poems</title><meta property="og:image" content="https://hayes.example/reading.jpg">'
               '</head><body><img src="/portrait.jpg" alt="Terrance Hayes at the lectern, &#8216;Lighthead&#8217;"><img src="/logo.png">'
               '<img src="https://ads.example/writer.jpg"></body></html>')
        site = ('<html><body><img src="https://sals.example/fry-crowd.jpg"><img src="https://sals.example/tiny.jpg">'
                '<img src="https://ads.example/writer.jpg"></body></html>')

        def get(url):
            if "news.example" in url:
                raise RuntimeError("robots.txt disallows")
            return 200, bio if "hayes" in url else site
        big = {"reading": (1600, 1067), "portrait": (1200, 1500), "fry-crowd": (1600, 1200), "tiny": (300, 225), "writer": (1600, 1041)}

        def grab2(c, dest):
            name = next(k for k in big if k in c["url"])
            Image.effect_noise(big[name], 40 + 10 * list(big).index(name)).convert("RGB").save(dest)
            return big[name]
        check(dig_sheets(out, get=get, grab=grab2, minutes=-1) is None and not (out / "dig" / "laid.json").exists(),
              "a part out of time reads nothing more and says run again")
        laid = dig_sheets(out, get=get, grab=grab2)
        d1 = next(g for g in laid if g["key"] == "d1")
        check([(c["from"], c["n"]) for c in d1["cands"]] == [("name", 101), ("name", 102)]
              and [c["n"] for c in next(g for g in laid if g["key"] == "d2")["cands"]] == [201]
              and next(g for g in laid if g["key"] == "d4")["cands"] == [] and "d3" not in [g["key"] for g in laid],
              "each Event's pictures numbered in its own range; a page that refuses us, one too small, the logo and a picture "
              "on two sites' pages dropped; an Event no finder answered isn't read")
        batch = (out / "dig" / "batch-1.txt").read_text()
        check('"page": "https://hayes.example/bio", "page_title": "Terrance Hayes & poems", "finder_says": "Hayes\'s own site"' in batch
              and "Terrance Hayes at the lectern, \u2018Lighthead\u2019" in batch and '"from": "name"' in batch,
              "the picker sees each picture's rung, its page, the page's title, why the finder chose it, and its alt text")
        check(json.loads((out / "dig" / "d1.json").read_text())["failed"]
              == ["Terrance Hayes Reading: https://news.example/hayes would not read (robots.txt disallows)"],
              "a page that couldn't be read is said once, with why")
        (out / "dig" / "picks.jsonl").write_text('{"event": "d1", "pick": "c102", "shows": "Terrance Hayes reading"}\n')
        fake = place_photos.Unsent("https://db.example")
        said = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 13, tzinfo=timezone.utc))
        rows_in = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        marked = sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH")
        check(len(rows_in) == 1 and rows_in[0]["event_id"] == "b1" and rows_in[0]["proposed_by"] == DIG and rows_in[0]["kind"] == "event"
              and rows_in[0]["source_url"] == "https://hayes.example/bio" and "credit" not in rows_in[0]
              and rows_in[0]["description"] == "Terrance Hayes reading",
              "the pick is saved as the Event's photo, linking the page it came from, marked the dig's")
        check(marked == ["b1", "b6"] and all(b == {"photo_dug_at": "2026-11-07T13:00:00+00:00"} for m, p, b in fake.calls if m == "PATCH"),
              "marked dug: the Event judged and the one with no page to read; not one whose pictures weren't judged, nor one no finder answered")
        check(said[0] == "[dig] 5 Events left bare by the photo step: 1 got a photo (name 1, site 0, news 0, posts 0), 1 still bare, "
                         "3 waiting for the next morning"
              and "[dig]   still bare: Pilates (no page found)" in said
              and "[dig]   waiting: Liver Fry (its pictures not judged)" in said and "[dig]   waiting: Choir Concert (no finder answered)" in said,
              f"the report block counts by rung and names what's bare and waiting: {said}")
        fake = place_photos.Unsent("https://db.example")
        check(dig_keep(out, db=fake) and fake.calls == [], "dig-keep run again sends nothing twice")
        fake = place_photos.Unsent("https://db.example")
        (out / "dig" / "kept.json").unlink()
        check("dry run" in dig_keep(out, dry_run=True, db=fake)[0] and fake.calls == [], "a dry run writes nothing")

        # event-photos 25: an exhibit keeps the other pieces of its show after its pick, in the picker's order
        lj = (out / "dig" / "laid.json").read_text()
        (out / "dig" / "laid.json").write_text(json.dumps([{**g, "exhibit": g["key"] == "d1"} for g in json.loads(lj)]))
        (out / "dig" / "picks.jsonl").write_text(
            '{"event": "d1", "pick": "c102", "shows": "A piece of the show", "pieces": ["c101", "c102", "c999", "c101"]}\n')
        fake = place_photos.Unsent("https://db.example")
        said = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 13, tzinfo=timezone.utc))
        rows_in = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        check([(r.get("position"), r.get("description"), r["kind"]) for r in rows_in]
              == [(None, "A piece of the show", "event"), (1, None, "event")]
              and len({r["url"] for r in rows_in}) == 2 and "1 exhibits with 2 pieces" in said[0],
              f"an exhibit's pick leads and its other piece follows at 1; the pick, an unknown and a repeat named again are "
              f"skipped: {rows_in} {said[0]}")
        (out / "dig" / "laid.json").write_text(lj)
        (out / "dig" / "kept.json").unlink()
        show = {"key": "d9", "exhibit": True, "cands": [{"n": n, "url": f"u{n}", **({"small": True} if n == 3 else {})}
                                                         for n in range(1, 15)]}
        named = ["c1", "c3"] + [f"c{n}" for n in range(4, 15)]
        got = pieces_of([{"event": "d9", "pick": "c2", "pieces": named}], [show])
        check([c["n"] for c in got["d9"]] == [1] + list(range(4, 12))
              and pieces_of([{"event": "d9", "pick": "c2", "pieces": named}], [{**show, "exhibit": False}]) == {}
              and pieces_of([{"event": "d9", "pick": "c2", "flyer": True, "pieces": named}], [show]) == {}
              and pieces_of([{"event": "d9", "pick": "c2"}], [show]) == {},
              "an exhibit's pieces: 10 at most with its pick, none small; none for another Event, a flyer or a pick alone")

        # dig-deeper 23: the paid rung, the place's own posts
        (out / "dig" / "picks.jsonl").write_text('{"event": "d1", "pick": "c102", "shows": "Terrance Hayes reading"}\n'
                                                 '{"event": "d2", "pick": "c201", "shows": "A crowd at last year\'s fry"}\n')
        listed = [{"entry_id": "sals", "name": "Sal's", "kind": "facebook", "url": "https://www.facebook.com/sals"},
                  {"entry_id": "sals", "name": "Sal's", "kind": "instagram", "url": "https://www.instagram.com/sals"},
                  {"entry_id": "studio", "name": "Studio", "kind": "facebook", "url": "https://www.facebook.com/studio", "hidden": True}]
        check(sorted(posts_pages([{"key": "d2", "events": [dug[1]]}, {"key": "d4", "events": [dug[5]]},
                                  {"key": "d9", "events": [{"place_entry_id": "sals", "source_name": "Sal's Bar"}]}], listed))
              == ["d2", "d9"], "a place's pages by its registry entry, else its name; never one Facebook hides")
        walk = {"key": "d8", "source_url": "https://www.facebook.com/joetownwinterwalkfestival/posts/pfbid05JK",
                "events": [{"source_name": "JoeTown WinterWalk Festival"}]}
        check(posts_pages([walk], listed)["d8"][0]["url"] == "https://www.facebook.com/joetownwinterwalkfestival"
              and posts_pages([{**walk, "source_url": "https://www.facebook.com/permalink.php?story_fbid=1&id=2"}], listed) == {},
              "a host off the list: the Facebook page its post was on")
        check(is_exhibit({"title": "Bréagán", "location": "Alice R. Rogers and Target Galleries, Collegeville"})
              and is_exhibit({"title": "Emily Sheehan Drawings Exhibition"})
              and is_exhibit({"title": "Reflection", "description": "The senior art show opens"})
              and not is_exhibit({"title": "Escape Room: History Heist", "location": "Stearns History Museum"})
              and not is_exhibit({"title": "Gingerbread Architecture", "description": "An optional museum tour follows"}),
              "an exhibit by its title, About or gallery; a museum's escape room or class is not one")
        named = {"d5": {"pages": [{"from": "artist", "url": "https://instagram.com/Chloe.Briggs/"},
                                  {"from": "artist", "url": "https://www.instagram.com/chloe.briggs"},
                                  {"from": "artist", "url": "https://www.instagram.com/p/DfFG3nHkVH3/"},
                                  {"from": "name", "url": "https://www.instagram.com/liam"}]}}
        show = {"key": "d5", "exhibit": True, "events": [{"place_entry_id": "sals"}]}
        got = posts_pages([show, {**show, "key": "d6", "exhibit": False}], listed, {**named, "d6": named["d5"]})
        check([p["url"] for p in got["d5"]] == ["https://www.facebook.com/sals", "https://www.instagram.com/sals",
                                               "https://www.instagram.com/chloe.briggs"]
              and got["d5"][2]["name"] == "@Chloe.Briggs" and got["d5"][2]["kind"] == "instagram"
              and len(got["d6"]) == 2,
              "an exhibit's posts add each artist's Instagram once, a post link or a non-artist page never; not for other Events")
        check(about_it("Liver Fry & Meat Raffle", "Meat raffle tonight! Liver and onions") == 3
              and about_it("Liver Fry", "Burger special") == 0, "a post that says the title's words is about it")

        class Apify:  # the dig's Apify: one Facebook task already there, $1 spent this month before
            def __init__(self, spent=1.0, cycle="2026-11-21T00:00:00.000Z"):
                self.calls, self.spent, self.cycle, self.looks = [], spent, cycle, 0

            def api(self, method, path, body=None):
                self.calls.append((method, path, body))
                if path == "/users/me/limits":
                    return {"data": {"monthlyUsageCycle": {"startAt": self.cycle}}}
                if path.startswith("/actor-tasks?"):
                    return {"data": {"items": [{"name": "bp-dig-facebook", "id": "tf"}, {"name": "bp-busy-facebook", "id": "tb"}]}}
                if path.startswith("/actor-tasks/tf/runs?desc"):
                    return {"data": {"items": [{"startedAt": "2026-11-22T12:00:00Z", "usageTotalUsd": self.spent},
                                               {"startedAt": "2026-11-20T12:00:00Z", "usageTotalUsd": 3.0}]}}
                if path.startswith("/actor-tasks/tb"):
                    raise AssertionError("the social watch's own runs are never the dig's spend")
                if path == "/actor-tasks":
                    return {"data": {"id": "ti"}}
                if "/runs?waitForFinish=0" in path:
                    return {"data": {"id": "rf" if "/tf/" in path else "ri"}}
                if path.startswith("/actor-runs/"):
                    self.looks += 1
                    done = self.looks > 2
                    rid = path.rsplit("/", 1)[1]
                    return {"data": {"status": "SUCCEEDED" if done else "RUNNING", "defaultDatasetId": "d" + rid,
                                     "usageTotalUsd": 0.05 if rid == "rf" else 0.02}}
                raise AssertionError(path)

            def items(self, dataset):
                if dataset == "drf":
                    return [{"url": "https://www.facebook.com/sals/posts/pfbidBURGER", "inputUrl": "https://www.facebook.com/sals",
                             "text": "Burger special", "timestamp": 1792000000,
                             "media": [{"photo_image": {"uri": "https://x.fbcdn.net/burger.jpg"}}]},
                            {"url": "https://www.facebook.com/sals/posts/pfbidFRY", "inputUrl": "https://www.facebook.com/sals",
                             "text": "Liver fry night was packed!", "timestamp": 1730000000,
                             "media": [{"photo_image": {"uri": "https://x.fbcdn.net/fry.jpg"}, "ocrText": "May be an image of 8 people"}]},
                            {"error": "not_available", "inputUrl": "https://www.facebook.com/other"}]
                return [{"url": "https://www.instagram.com/p/BAND/", "ownerUsername": "sals", "caption": "BLT Band tonight",
                         "timestamp": "2026-10-01T01:00:00.000Z", "displayUrl": "https://scontent.cdninstagram.com/band.jpg"}]
        sizes2 = {"burger": (1440, 1440), "fry": (2048, 1536), "band": (1080, 1350)}

        def grab3(c, dest):
            name = next(k for k in sizes2 if k in c["url"])
            Image.effect_noise(sizes2[name], 50 + 10 * list(sizes2).index(name)).convert("RGB").save(dest)
            return sizes2[name]
        real = social.api, social.items
        fake_apify = Apify()
        social.api, social.items = fake_apify.api, fake_apify.items
        try:
            now = datetime(2026, 11, 7, 13, tzinfo=timezone.utc)
            first = dig_posts(out, now=now, grab=grab3, minutes=-1, listed=listed, wait=0)
            starts = [(p, b) for m, p, b in fake_apify.calls if "/runs?waitForFinish=0" in p]
            again = dig_posts(out, now=now, grab=grab3, listed=listed, wait=0)
        finally:
            social.api, social.items = real
        check(first is None and len(starts) == 2 and sum("/runs?waitForFinish=0" in p for m, p, b in fake_apify.calls) == 2,
              "the posts runs start once; a part out of time says run again, and the next part waits on the same runs")
        fb, ig = dict(starts)["/actor-tasks/tf/runs?waitForFinish=0&maxTotalChargeUsd=0.06"], next(b for p, b in starts if "/ti/" in p)
        check(fb["startUrls"] == [{"url": "https://www.facebook.com/sals"}] and fb["onlyPostsNewerThan"] == "2025-11-07"
              and "onlyPostsOlderThan" not in fb and ig["usernames"] == ["https://www.instagram.com/sals"]
              and any(p == "/actor-tasks" and b["actId"] == POSTS_ACTORS["instagram"] for m, p, b in fake_apify.calls),
              "a title with only a site photo goes on to its place's posts (the newest of the year), 10 cents a place, "
              "the dig's own tasks (made the first time)")
        d2p = next(g for g in again if g["key"] == "d2")
        check([c["url"].rsplit("/", 1)[1] for c in d2p["cands"]] == ["fry-crowd.jpg", "fry.jpg", "burger.jpg", "band.jpg"]
              and [c["from"] for c in d2p["cands"]] == ["site", "posts", "posts", "posts"]
              and [c["n"] for c in d2p["cands"]] == [201, 251, 252, 253] and [g["key"] for g in again] == ["d2"]
              and '"posted": "2024-10-27"' in (out / "dig" / "posts" / "batch-1.txt").read_text(),
              "the free rungs' pick first, beside its place's posts (the one about it first, then the newest), each "
              "numbered apart and dated")
        (out / "dig" / "posts" / "picks.jsonl").write_text(json.dumps({"event": "d2", "pick": f"c{d2p['cands'][1]['n']}",
                                                                        "shows": "A full room at liver fry night"}) + "\n")
        (out / "dig" / "kept.json").unlink(missing_ok=True)
        fake = place_photos.Unsent("https://db.example")
        said = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 14, tzinfo=timezone.utc))
        rows_in = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        check(sorted(r["event_id"] for r in rows_in) == ["b1", "b2", "b3"]
              and {r["credit"] for r in rows_in if r["event_id"] != "b1"} == {"Sal's"}
              and {r["source_url"] for r in rows_in if r["event_id"] != "b1"} == {"https://www.facebook.com/sals/posts/pfbidFRY"},
              "the picker took the post over the site's photo: saved for both dates, credited to the place, linking its post")
        (out / "dig" / "kept.json").unlink()
        (out / "dig" / "posts" / "picks.jsonl").write_text('{"event": "d2", "pick": "c201", "shows": "A crowd at last year\'s fry"}\n')
        fake = place_photos.Unsent("https://db.example")
        kept_site = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 14, tzinfo=timezone.utc))
        check({r["source_url"] for m, p, b in fake.calls if p == "place_photos" for r in b if r["event_id"] == "b2"}
              == {"https://sals.example/fry"} and "site 2" in kept_site[0],
              "the picker kept the site's photo over the posts: that one is saved")
        (out / "dig" / "posts" / "picks.jsonl").write_text(json.dumps({"event": "d2", "pick": f"c{d2p['cands'][1]['n']}",
                                                                        "shows": "A full room at liver fry night"}) + "\n")
        check(sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH") == ["b1", "b2", "b3", "b6"],
              "every Event the dig finished is marked, posts included")
        check(said[0].startswith("[dig] 5 Events left bare by the photo step: 3 got a photo (name 1, site 0, news 0, posts 2)")
              and said[1] == "[dig] Apify for the dig: $0.07 this morning, $1.07 of $5 this month",
              f"the report counts the posts rung and the dig's Apify money: {said[:2]}")
        (out / "dig" / "posts" / "picks.jsonl").unlink()
        (out / "dig" / "kept.json").unlink()
        fake = place_photos.Unsent("https://db.example")
        said = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 14, tzinfo=timezone.utc))
        check(sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH") == ["b1", "b6"]
              and "[dig]   waiting: Liver Fry (its posts' pictures not judged)" in said,
              "a title whose posts weren't judged waits for the next morning, unmarked")
        for f in (out / "dig" / "posts").iterdir():
            f.unlink()
        (out / "dig" / "kept.json").unlink()
        broke = Apify(spent=4.95)
        social.api, social.items = broke.api, broke.items
        try:
            none = dig_posts(out, now=now, grab=grab3, listed=listed, wait=0)
            held = Apify(spent=0, cycle="2026-10-21T00:00:00.000Z")
            social.api = held.api
            check(dig_spend(now) == POSTS_MONTH and not any("/actor-tasks" in p for m, p, b in held.calls),
                  "in Apify's month before the dig's first, it spends nothing")
        finally:
            social.api, social.items = real
        fake = place_photos.Unsent("https://db.example")
        said = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 14, tzinfo=timezone.utc))
        rows_in = [r for m, p, b in fake.calls if p == "place_photos" for r in b]
        check(none == [] and not any("/runs?waitForFinish=0" in p for m, p, b in broke.calls)
              and sorted(p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH") == ["b1", "b2", "b3", "b6"]
              and {r["source_url"] for r in rows_in if r["event_id"] in ("b2", "b3")} == {"https://sals.example/fry"}
              and said[0].startswith("[dig] 5 Events left bare by the photo step: 3 got a photo (name 1, site 2, news 0, posts 0)"),
              f"at the month's $5 nothing is read and the free rungs' site photo stands: {said}")
        (out / "dig" / "kept.json").unlink()
        (out / "dig" / "picks.jsonl").write_text('{"event": "d1", "pick": "", "shows": ""}\n{"event": "d2", "pick": "", "shows": ""}\n')
        fake = place_photos.Unsent("https://db.example")
        said = dig_keep(out, db=fake, now=datetime(2026, 11, 7, 14, tzinfo=timezone.utc))
        check("[dig]   still bare: Liver Fry (pages on site; the month's money for posts was spent)" in said,
              f"a title left bare at the limit says why: {said}")
        check(not {"b2", "b3"} & {p.split("=eq.")[1] for m, p, b in fake.calls if m == "PATCH"},
              "a title left bare at the limit stays unmarked: its posts weren't read, so it is no look")

    def asked(new, kept_rows, others):
        class Kept:
            calls = []

            def rest(self, method, path, body=None, prefer=None):
                self.calls.append(path)
                return others if path.startswith("club_events") else kept_rows
        db = Kept()
        return kept_photos(db, new), db.calls
    others = [{"id": "o1", "title": "Reflection", "place_entry_id": "arts"}, {"id": "o2", "title": "Reflection", "place_entry_id": "arts"},
              {"id": "o3", "title": "Bréagán", "place_entry_id": "sju"}, {"id": "o4", "title": "Reflection", "place_entry_id": "elsewhere"}]
    kept_rows = [{"id": 10, "event_id": "o1", "url": "u/older", "proposed_by": None},
                 {"id": 20, "event_id": "o2", "url": "u/sheehan", "proposed_by": "Jesse, 2026-11-02"},
                 {"id": 30, "event_id": "o3", "url": "u/calendar", "proposed_by": OWN},
                 {"id": 40, "event_id": "o4", "url": "u/elsewhere", "proposed_by": None},
                 {"id": 60, "event_id": "o1", "url": "u/copy", "proposed_by": FOLLOW}]
    got, paths = asked([{"id": "n1", "title": "Reflection", "place_entry_id": "arts"}, {"id": "n2", "title": "Bréagán", "place_entry_id": "sju"},
                    {"id": "n3", "title": "Reflection", "place_entry_id": "other"}, {"id": "n4", "title": "Reflection", "place_entry_id": None}],
                   kept_rows, others)
    check({k: v["url"] for k, v in got.items()} == {"n1": "u/sheehan"},
          "the newest kept photo of the title at its place follows; this step's own pick doesn't, nor an earlier copy, nor another "
          "place's, nor to an Event with no place")
    check(all("place_entry_id=in." in p or "entry_id=in." in p for p in paths) and "kind=eq.event" in paths[1]
          and "event_id=in." not in paths[1], "both reads are bounded by the morning's places, and only photos are asked for, not flyers")
    got, calls = asked([{"id": "n5", "title": 'Say "Hi", All', "place_entry_id": "p"}], [], [])
    check(got == {} and quote('("Say \\"Hi\\", All")') in calls[0] and len(calls) == 1,
          "a title with quotes and a comma is asked for whole; no Event of it, no photo asked for")
    # BP app watch-every-place 24: a second look at an Event whose host posted a new cover or a later post.
    import place_photos
    now = datetime(2026, 11, 16, 22, tzinfo=timezone.utc)
    ev = lambda i, **kw: {"id": i, "title": "Winter Wreath Class", "event_date": "2026-12-05", "location": "Sunny Mary Meadow",
                          "description": "Wreaths.", "category": "learn_make", "sport": None, "team_ids": None,
                          "source_name": "Sunny Mary Meadow", "source_url": "https://www.facebook.com/events/1107906461871802/",
                          "place_entry_id": "sunny-mary-meadow", "photo_checked_at": None, **kw}
    asked = []

    class Again:
        def rest(self, method, path, body=None, prefer=None):
            asked.append(path)
            if path.startswith("club_events"):
                return [ev("cover"), ev("new")]
            return [{"source_name": "Bad Habit Brewing", "source_url": "https://www.facebook.com/badhabit/posts/pfbid0",
                     "first_seen": "2026-11-15T20:00:00+00:00",
                     "club_events": ev("post", photo_checked_at="2026-11-10T12:00:00+00:00")},
                    {"source_name": "Sunny Mary Meadow", "source_url": "https://www.facebook.com/sunnymary/posts/pfbid1",
                     "first_seen": "2026-11-09T20:00:00+00:00",
                     "club_events": ev("seen", photo_checked_at="2026-11-10T12:00:00+00:00")},
                    {"source_name": "Sunny Mary Meadow", "source_url": "https://www.facebook.com/events/1107906461871802/",
                     "first_seen": "2026-11-16T20:00:00+00:00", "club_events": ev("listing")},
                    {"source_name": "Stearns History Museum", "source_url": "https://www.facebook.com/events/2933954456984190/",
                     "first_seen": "2026-11-16T20:00:00+00:00",
                     "club_events": ev("site", source_url="https://museum.example/event-1", photo_checked_at="2026-11-15T12:00:00+00:00")},
                    {"source_name": "Stearns History Museum", "source_url": "https://www.facebook.com/events/2933954456984190/",
                     "first_seen": "2026-11-16T20:00:00+00:00",
                     "club_events": ev("both", source_url="https://museum.example/event-2", photo_checked_at="2026-11-15T12:00:00+00:00")},
                    {"source_name": "JoeTown", "source_url": "https://www.instagram.com/p/Cy/",
                     "first_seen": "2026-11-16T20:00:00+00:00",
                     "club_events": ev("both", source_url="https://museum.example/event-2", photo_checked_at="2026-11-15T12:00:00+00:00")},
                    {"source_name": "Bad Habit Brewing", "source_url": "https://www.instagram.com/p/Cx/",
                     "first_seen": "2026-11-16T20:00:00+00:00", "club_events": ev("game", sport="Hockey")}]
    again = todo_again(Again(), now, skip={"new"})
    check([e["id"] for e in again] == ["cover", "post", "both", "site"] and again[1]["source_url"].endswith("pfbid0")
          and again[1]["source_name"] == "Bad Habit Brewing" and again[3]["source_url"].endswith("/events/2933954456984190/")
          and again[3]["source_name"] == "Stearns History Museum" and again[2]["source_name"] == "JoeTown"
          and "photo_checked_at=is.null" in asked[0] and "source_words=not.is.null" in asked[0]
          and "created_at=lt." in asked[0] and "first_seen=gte." in asked[1],
          "looked at again: a new cover, or a post or a Facebook event first seen since the last look (credited to its "
          "poster or host; a post before a Facebook event seen the same days); not a new Event, a post seen before, the "
          "Event's own Facebook event read again, or a game")

    class Photos:
        def rest(self, method, path, body=None, prefer=None):
            return [{"id": 7, "event_id": "cover", "kind": "flyer", "url": "https://x/flyer.webp", "proposed_by": OWN},
                    {"id": 8, "event_id": "cover", "kind": "event", "url": "https://x/photo.webp", "proposed_by": OWN},
                    {"id": 9, "event_id": "post", "kind": "event", "url": "https://x/kept.webp", "proposed_by": "Jesse, 2026-11-02"}]
    left, own = showing(Photos(), [ev("cover"), ev("post")])
    check([e["id"] for e in left] == ["cover"] and [r["id"] for r in own["cover"]] == [7, 8],
          "a person's photo stays (its Event isn't laid out); this step's own picks are what it shows now")
    check(showing(Photos(), []) == ([], {}), "nothing to look at again: no photo read asked for")

    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        (out / "photos").mkdir()
        Image.new("RGB", (1200, 900), "white").save(out / "photos" / "c1.png")
        Image.new("RGB", (1200, 900), "white").save(out / "photos" / "c2.jpg")
        group = {"key": "e1", "title": "Winter Wreath Class", "source_url": ev("cover")["source_url"], "events": [ev("cover")],
                 "retire": [{"id": 7, "kind": "flyer"}, {"id": 8, "kind": "event"}],
                 "cands": [{"n": 1, "url": "https://x/photo.webp", "from": "now showing", "page": "https://x/photo.webp",
                            "file": str(out / "photos" / "c1.png"), "w": 1200, "h": 900, "about": ""},
                           {"n": 2, "url": "https://fb/cover.jpg", "from": "listing", "page": ev("cover")["source_url"],
                            "file": str(out / "photos" / "c2.jpg"), "w": 1200, "h": 900, "about": "", "by": "Co-host"}]}
        (out / "photos" / "events.json").write_text(json.dumps([group]))
        for pick, flyer, sent, gone in (("c1", False, [], None),
                                        ("c2", False, ["POST rpc/retire_pictures", "PUT", "POST place_photos"], [8]),
                                        ("c2", True, ["POST rpc/retire_pictures", "PUT", "POST place_photos"], [7, 8])):
            (out / "event_photos.jsonl").write_text(json.dumps({"event": "e1", "pick": pick, "shows": "Wreaths on a table",
                                                                "flyer": flyer}) + "\n")
            (out / "photos" / "kept.json").unlink(missing_ok=True)
            fake = place_photos.Unsent("https://db.example")
            line = keep(out, db=fake, now=now)
            calls = [m if m == "PUT" else f"{m} {p.split('?')[0]}" for m, p, b in fake.calls if m != "PATCH"]
            check(calls == sent and any(m == "PATCH" and "photo_checked_at" in b for m, p, b in fake.calls)
                  and (gone is None or next(b for m, p, b in fake.calls if p == "rpc/retire_pictures")
                                     == {"p_ids": gone, "p_by": "event photos", "p_why": "a better pick for the Event"})
                  and all(r["credit"] == "Co-host" for m, p, b in fake.calls if p == "place_photos" for r in b),
                  {None: "what it shows now kept: nothing written but the look",
                   8: "a new cover photo beats it: its own photo retired (its own flyer stays), then the new one saved, "
                      "credited to whose Facebook event it is",
                   7: "a new flyer picked over it: its own photo and flyer retired, so the flyer shows"}[gone and gone[0]]
                  + f" ({calls}; {line})")

    # The photo judge (event-photos 30): what it lays out, and what its verdicts write.
    class JudgeDb:
        def __init__(self):
            self.calls = []

        def rest(self, method, path, body=None, prefer=None):
            self.calls.append((method, path, body))
            if method != "GET":
                return None
            ev = lambda t, d, where, about: {"title": t, "event_date": d, "location": where, "description": about,
                                             "status": "approved"}
            if "club_events" in path:
                assert "club_events!event_id!inner(" in path  # a bare embed is refused: two links (event_photo_fit)
                return [{"id": 1, "url": "u1", "kind": "event", "source_url": "https://facebook.com/parish/posts/1",
                         "club_events": ev("Fish Fry", "2026-12-04", "Parish hall", "Lent")},
                        {"id": 2, "url": "u1", "kind": "event", "club_events": ev("Fish Fry", "2026-12-11", "Parish hall", "Lent")},
                        {"id": 3, "url": "u2", "kind": "flyer", "club_events": ev("Senior Art Show", "2026-11-30", "Arts center", "")}]
            return [{"id": 4, "url": "u3", "kind": "news", "board_items": {"title": "New winter menu", "blurb": "Soups",
                     "source_name": "The Cafe", "status": "published", "created_at": "2026-11-21T10:00:00+00:00"}}]

    with tempfile.TemporaryDirectory() as tmp:
        out, db = Path(tmp), JudgeDb()
        judge(out, now=datetime(2026, 11, 22, 12, tzinfo=timezone.utc), db=db, grab=lambda url, dest: (1200, 900))
        laid = json.loads((out / "judge" / "laid.json").read_text())
        lines = [json.loads(x) for x in (out / "judge" / "batch-1.txt").read_text().splitlines()]
        check([x["title"] for x in lines] == ["Senior Art Show", "Fish Fry", "New winter menu"]
              and lines[0].get("flyer") and lines[0].get("exhibit") and lines[1]["dates"] == ["2026-12-04", "2026-12-11"]
              and lines[2].get("news") and laid["p2"]["ids"] == [1, 2] and not any("why" in x or "shows" in x for x in lines)
              and lines[1]["found_on"] == "https://facebook.com/parish/posts/1"
              and [json.loads(x) for x in (out / "judge" / "look-1.txt").read_text().splitlines()]
              == [{"photo": "p2", "image": str(out / "judge" / "p2.png")}],
              "judge: one line per picture with what it runs on and none of the picker's reasons, the soonest Event first, "
              "the photo alone for the looker (no flyer, exhibit or News), "
              f"one picture's dates together, a flyer and an exhibit marked, then the News ({lines})")
        tall = out / "tall.png"
        Image.new("RGB", (1067, 1600)).save(tall)
        frames(tall, out / "tall-frames.png", h=100)
        check(Image.open(out / "tall-frames.png").size == (98 + 20 + 80, 100) and "frames" not in lines[0]
              and shown_whole((1067, 1600)) and shown_whole((1600, 1067)) and not shown_whole((2000, 1333)),
              "judge: the Event page's top and the Daily side by side, none for a flyer; a 1067 x 1600 photo shows whole")
        check(all("judged=is.null" in p and "position=eq.0" in p and "status=eq.live" in p for m, p, b in db.calls
                  if p.startswith("place_photos")),
              "judge: only live pictures no judge has seen, each card's lead")
        (out / "judge" / "verdicts.jsonl").write_text("\n".join([json.dumps({"photo": "p1", "verdict": "run", "why": "The show's art"}),
                                                                   json.dumps({"photo": "p2", "verdict": "down", "why": "Another event"}),
                                                                   json.dumps({"photo": "p9", "verdict": "down"}), "not json"]) + "\n")
        db = JudgeDb()
        said = judge_keep(out, db=db)
        check([(p, b) for m, p, b in db.calls] == [("rpc/judge_photos", {"p_ids": [3], "p_verdict": "run", "p_why": "The show's art"}),
                                                  ("rpc/judge_photos", {"p_ids": [1, 2], "p_verdict": "down", "p_why": "Another event"})]
              and said == ["[judge] 2 of 3 photos judged: 1 run, 0 weak, 1 taken down; 1 wait for the next morning",
                           "[judge]   taken down: Fish Fry: Another event"]
              and (out / "judge" / "report.txt").read_text().splitlines() == said,
              f"judge-keep: each verdict on every row of its picture, down retired, a line it never laid out ignored ({said})")

    class MatchDb(JudgeDb):
        def rest(self, method, path, body=None, *a, **k):
            if path != "rpc/photos_to_match":
                return super().rest(method, path, body, *a, **k) if path.startswith("place_photos") else self.calls.append((method, path, body))
            row = lambda i, title, url, **more: {"event_id": f"e{i}", "title": title, "event_date": "2026-12-29", "location": "SJU", "host": "sju",
                                                 "about": "High school", "photo_id": i, "url": url, "kind": "scene", "shows": "A Johnnie", "source_url": "https://x/"}
            return [row(1, "Classic", "m1"), row(2, "Classic", "m1"), row(3, "Jazz V", "m2"), row(4, "Yoga", "m3"), row(5, "Quilts", "m4")]

    with tempfile.TemporaryDirectory() as tmp:
        out, db = Path(tmp), MatchDb()
        judge(out, now=datetime(2026, 11, 22, 12, tzinfo=timezone.utc), db=db, grab=lambda url, dest: (1200, 900))
        lines = [json.loads(x) for x in (out / "judge" / "batch-1.txt").read_text().splitlines()]
        keys = {x["title"]: x["photo"] for x in lines if x.get("matched")}
        check(list(keys) == ["Classic", "Jazz V", "Yoga", "Quilts"] and lines[-1]["shows"] == "A Johnnie" and lines[-1]["host"] == "sju",
              "judge: a photo the app matched to an Event is laid out once per title, with who it shows")
        say = lambda name, said: (out / "judge" / name).write_text("\n".join(json.dumps({"photo": keys[t], "verdict": v, "why": "w"}) for t, v in said.items()))
        say("verdicts.jsonl", {"Classic": "down", "Jazz V": "down", "Yoga": "run", "Quilts": "down"})
        judge_second(out)
        check([json.loads(x) for x in (out / "judge" / "second-1.txt").read_text().splitlines()]
              == [x for x in lines if x.get("title") in ("Classic", "Jazz V", "Quilts") and x.get("matched")],
              "judge-second: only the matched photos sent down, in the first judge's very words, nothing of what was said")
        say("second.jsonl", {"Classic": "down", "Jazz V": "weak"})
        db.calls.clear()
        said = judge_keep(out, db=db)
        saved = next(b["p_rows"] for m, p, b in db.calls if p == "rpc/save_photo_fit")
        check([(r["event_id"], r["verdict"]) for r in saved] == [("e1", "down"), ("e2", "down"), ("e3", "split"), ("e4", "run")]
              and "1 run, 0 weak, 1 taken off, 1 split; 1 wait" in said[1],
              f"judge-keep: two downs take it off each of its Events, one is a split that stays, an unanswered one waits ({said})")

    print(f"{ok} passed, {bad} failed")
    return bad == 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["prepare", "keep", "dig", "dig-sheets", "dig-posts", "dig-keep", "judge",
                                                "judge-second", "judge-keep"])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--all", action="store_true", help="dig: the weekly pass today, whatever the day")
    ap.add_argument("--town", default=DEFAULT, help="the town whose photo folder the photos go in")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv)
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    global TOWN
    TOWN = lookup(a.town)["photo_slug"]
    if a.step == "prepare":
        prepare(out_dir())
    elif a.step == "keep":
        keep(out_dir(), a.dry_run)
    elif a.step == "dig":
        dig(out_dir(), weekly=True if a.all else None)
    elif a.step == "dig-sheets":
        dig_sheets(out_dir())
    elif a.step == "dig-posts":
        dig_posts(out_dir())
    elif a.step == "dig-keep":
        dig_keep(out_dir(), a.dry_run)
    elif a.step == "judge":
        judge(out_dir())
    elif a.step == "judge-second":
        judge_second(out_dir())
    elif a.step == "judge-keep":
        judge_keep(out_dir(), a.dry_run)
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
