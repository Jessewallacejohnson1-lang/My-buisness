#!/usr/bin/env python3
"""
social.py: the social watch's script half (registry ADR-020, amended 2026-10-22). Places'
public Facebook and Instagram posts, read through Apify and never logged in, laid out exactly
as morning.py lays out changed pages, so the routine's next steps are the morning job's own:
the cheap model flags (flag.md), the routine's model judges (judge.md), and `morning.py save`
writes Events and News (morning.md's Read and judge, and Save). The routine's steps are
sources/models/social.md.

Apify reads the pages on its own clock (Jesse, 2026-10-23: "apify has direct sourcing"), so a
check never waits on the Claude plan: saved tasks hold each list's pages, and schedules start them.
The busy list (`bp-busy-<kind>`) is read once a day at 7pm Chicago (Jesse, 2026-11-15, BP app watch-every-place
26: 69% of twice-a-day reads found nothing new; 9:30am and 7pm from 2026-11-10, noon and 9pm before). Every other page is read once a week, a seventh of them each day at
3pm (`bp-weekly-<day>-<kind>`, with the Facebook Events tabs that list events and Facebook's own events page for the
town on Mondays and Saturdays: page_lists; Saturday's search task also reads again every Event linked to a Facebook
event that starts after it, so a new date, time, place, About or cover, or a cancelling, reaches it: rereads, BP app
watch-every-place 24 and 41). A page's day is its `day` in the list,
set so each day reads a mix of kinds (Jesse, 2026-11-11: "divide the type of events up so a reading
can get a variety"; until then every page was read on Thursdays, one big drop a week). Each read
reaches back to an hour before its task's last good read (since), so a run that the monthly cap or
Facebook stopped is read up by the next. The routines come half an hour or more later
and read whatever Apify saved since the last check they finished, so one the plan's usage limit
skipped (the 9pm one on 2026-10-22) is read by the next.

  setup           makes or updates the tasks and schedules from sources/social/<town>.json, and
                  deletes the busy and weekly ones the list no longer has; run it after the list
                  changes (prepare also refreshes the tasks' pages and how far back they read)
  prepare busy    the busy list's Apify runs that finished since the last busy check
  prepare weekly  the weekly runs that finished since the last weekly check. Either works in parts
                  of about 6 minutes, as morning.py prepare does: run it again while it prints
                  "run again"
  done            after `morning.py save`: marks those runs read, so the next check starts after
                  them. A check that stopped early never marks, and the next reads its runs too.
                  It repeats the pictures line, so the answer carries what pictures cost.
  spend           one line for the morning report, "Apify: $X of $Y this month", with a
                  heads-up past 3/4 of the cap and at the cap (Jesse, 2026-11-04: no slowdown,
                  just say). The cap is whatever Apify reports. The 8 AM check emails this line
                  the morning it first passes either one (private.apify_level, BP app loopholes 13).

A host or co-host of a found Event (an Events tab's, the town search's or a read again's) that the page list lacks
is named once per check (`[social] Hosts a found Event, not on the list`, unlisted_hosts): a proposed page, added when
two separate agent checks agree (BP app watch-every-place 34). Tags in posts are accounts.py's `tagged`, monthly.

When Apify turns the whole account off (2026-11-16: an unpaid invoice), its spend still reads as usual and only
writes are refused, so for two days the checks blamed the network secret and judged days of old posts again (BP app
watch-every-place 36). Now `spend`, `prepare` and the morning report's social line each say that Apify refuses every
run, and why, and prepare reads nothing until it is settled.

A busy-list Instagram page with `"stories": true` also has its stories read, once a day by the 7pm busy run
(STORIES_AT: a story lasts 24 hours, so one read a day sees each), through a no-login Apify actor (BP app
watch-every-place 25; Jesse, 2026-11-14: JoeTown "post city events and new things downtown it will help us find
sources to check"). A story's words are on its picture, so each comes with its picture, the post it shares, the
accounts it tags and its link; accounts.py's `tagged` lists the accounts the stories tag.

A post whose caption is short or gives no time of day also gets its pictures read (Jesse,
2026-10-26): Obbink's trivia night on Oct 29 was on its picture alone, under a one-line caption
("come out to the cocktail lounge…"), and the judge dropped it as a teaser. prepare downloads
up to PICTURES of the post's pictures from the address Apify saved, shrunk, into
.runs/morning/pictures/, and the post's page names them for the cheap model to open. Apify
already returns the addresses, so this costs nothing on Apify; it costs the Claude plan the
tokens of looking at them, which prepare prints as one `[social] pictures` line.

A page Apify says is "not available", or returns nothing at all for, on three reads in a row is set
aside (BP app smooth-mornings 04); "no new posts" is a good read, and a run that missed more than
half its pages (Facebook blocking Apify, a run stopped at its cap) counts against none. The next sync
takes it off its paid list and its day's weekly read tries it, a busy page every week and a weekly page
in the first week of each month; a good read puts it back. A weekly page that posts nothing new
QUIET_AFTER reads in a row is set aside the same way and read in the first week of each month, until
it posts again (Jesse, 2026-11-11). Each page is named once when set aside and once when back.

The mark lives in Apify's own storage (the named key-value store `bp-social-watch`, records
`read-busy` and `read-weekly`), so it survives each routine's throwaway copy; so do the set-aside
pages (record `missed`), saved by `done` with the mark.

Everything lands in .runs/morning/, the morning job's folder (each routine runs in its own copy
of the repository). In the cloud, Apify's REST API is called with no key: the environment's
network secret for api.apify.com adds it on the way out, so the token never enters the session.
APIFY_TOKEN in the environment is used when set; on a Mac with neither, the calls go through
Composio. Only Apify's schedules start paid runs; each task has its own spending cap.

  python3 sources/scripts/social.py setup [--town T]
  python3 sources/scripts/social.py prepare busy|weekly [--today YYYY-MM-DD] [--town T]
  python3 sources/scripts/social.py done [--town T]
  python3 sources/scripts/social.py spend
  python3 sources/scripts/social.py --selftest
"""

import argparse, contextlib, hashlib, io, json, math, os, re, shutil, subprocess, sys, tempfile, time, urllib.error, urllib.request
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import parse_qs, quote, urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parent))
from registry import find_root, load
from read_events import LOCAL
from run import late, failing, ASIDE_AFTER
from morning_run import Run
from batch import layout
from towns import TOWNS, DEFAULT, lookup
import composio

TOWN = DEFAULT  # the town whose page list is read: --town sets it
API = "https://api.apify.com/v2"
POSTS = 20  # most posts read per page per check; a busy page posts a few a day at most
ACTORS = {  # (actor, spending cap in USD per run) for each kind of read; a weekly cap is one day's share
    # Cheaper no-login actors since 2026-11-29 (Jesse: "yes", BP app sourcing-costs 02: each matched a paid run on the
    # same pages for $0.18 in all). They bill nothing for a page with nothing new: Facebook $0.0018 a post, Instagram
    # $0.0004 a post, an event $0.0027, stories $0.009 an account (BRONZE, Nov 2026).
    ("busy", "facebook"): ("alfalfa~facebook-posts-scraper", 0.60),
    ("busy", "instagram"): ("topapi~instagram-scraper", 0.30),
    ("weekly", "facebook"): ("alfalfa~facebook-posts-scraper", 1.50),
    ("weekly", "instagram"): ("topapi~instagram-scraper", 0.60),
    ("weekly", "events"): ("alfalfa~facebook-events-scraper", 1.50),
    # The town's events page stays on Apify's own actor: the cheaper one gave only its first batch (12 events of 20,
    # sourcing-costs 02). Up to SEARCH_EVENTS each at a cent, and the Events read again (rereads), a cent each.
    ("weekly", "search"): ("apify~facebook-events-scraper", 2.50),
    ("busy", "stories"): ("memo23~instagram-stories-highlights-scraper", 0.50),  # Apify refuses a cap under $0.50 on some actors
}
# The actors used until 2026-11-29, kept to switch back to in one line each (sourcing-costs 02).
OFFICIAL = {"facebook": "apify~facebook-posts-scraper", "instagram": "apify~instagram-post-scraper",
            "events": "apify~facebook-events-scraper", "stories": "datavoyantlab~advanced-instagram-stories-scraper"}
# These write a billed `no_items` row for a page with nothing new, so a page with no row was not read. Every other actor
# writes nothing for it, so there a page with no row read fine and posted nothing (tally). Apify's ids of OFFICIAL's.
EMPTY_ROWS = {"KoJrdxJCTtpon81KY", "nH2AHrwxeTRJoN5hX", "UZBnerCFBo5FgGouO", "dLL7b34nRrgN6ZV24"}
FB_EVENT = re.compile(r"facebook\.com/events/(\d+)")
SEARCH_DAYS = ("mon", "sat")  # the town search's days (BP app watch-every-place 26)
# Every upcoming Event linked to a Facebook event is read again in this day's search task: 2 reads on Mon and Sat found
# 1 real change for 85 cents a week (Jesse, 2026-11-22: "yes", BP app watch-every-place 41)
REREAD_DAY = "sat"
QUARTER = (1, 4, 7, 10)  # months whose first week reads every Facebook page's Events tab (watch-every-place 26)
SEARCH_EVENTS = 50  # most events each search page reads (maxEvents is per start URL); Apify bills each one, a cent apiece
NEAR_KM = 10  # a found event farther than this from the town, by its map position, is someone else's
# A family's own day found by the search never reaches a model (a child's first birthday, 2026-11-03)
PRIVATE_DAY = re.compile(r"\bbirthday|\bbaby shower|\bbridal shower|\bwedding|\bgraduation party|\bcelebration of life|\bfuneral", re.I)
DAYS = ("sun", "mon", "tue", "wed", "thu", "fri", "sat")  # cron's order: 0 is Sunday
WEEKLY_AT = 15  # o'clock, Chicago: each day's share of the weekly list
# Apify's clock, Chicago time: (schedule, cron, run). A busy schedule starts the busy tasks, a day's
# weekly one that day's tasks.
SCHEDULES = ([("bp-busy-7pm", "0 19 * * *", "busy")]  # once a day (watch-every-place 26); setup deletes bp-busy-930am
             + [(f"bp-weekly-{d}", f"0 {WEEKLY_AT} * * {i}", "weekly") for i, d in enumerate(DAYS)])
STORIES_AT = "bp-busy-7pm"  # the one busy schedule that also reads stories: once a day is every story, at about $3 a month
OVERLAP = timedelta(hours=1)  # a read reaches this far before its task's last good read, so a post that lands while a run starts is never lost
QUIET_AFTER = 4  # weekly reads in a row with no new post before a weekly page is read once a month (Jesse, 2026-11-11)
HEADS_UP = 0.75  # of the cap; private.apify_level says the same for the 8 AM email
STORE = "bp-social-watch"
LOOKBACK = {"busy": timedelta(days=8), "weekly": timedelta(days=15)}  # never reads runs older than this
DONE = ("SUCCEEDED", "FAILED", "ABORTED", "TIMED-OUT")
WAIT = 480  # seconds, over every part, that a check waits for an Apify run still going

# Pictures (Jesse, 2026-10-26: the words on a post's picture, when its caption doesn't say enough)
PICTURES = 3        # most read per post: a carousel's flyer is often its second or third slide
SHORT_WORDS = 30    # a caption under this many words has its pictures read, a time of day or not
WORDS_MAX = 10000   # a post's own words kept for its News page, as board_items.post_words allows (town-feed 65)
CLOCK = re.compile(r"\b\d{1,2}(:\d{2})?\s*(a\.?m\b|p\.?m\b)|\b\d{1,2}:\d{2}\b|\bnoon\b|\bmidnight\b", re.I)
LONG_SIDE = 1568    # px; a flyer's small print stays readable (Instagram posts are 1080 wide anyway)
UA = "BlockPartyBot/1.0 (+https://blockpartystjoe.com)"
# What looking at a picture costs, in list-price dollars per million picture tokens (the routines
# run on Jesse's Claude plan, so it is plan usage, not a bill). A picture costs about one token per
# 750 pixels. The cheap model (Haiku 5.5, $0.10 in) writes it to its cache at twice that, then
# carries it through the batch's ~40 later turns at a tenth: about $0.60. The judge (Sonnet 5.5,
# $2 in) opens only pictures an item rests on: $4 to cache, ~20 later turns at $0.20, about $8.
CHEAP_PER_M, JUDGE_PER_M = 0.60, 8.0


def task_name(run, kind, day=None):
    return f"bp-{run}-{day}-{kind}" if day else f"bp-{run}-{kind}"


def day_of(page):
    """The day of the week a page's weekly read falls on: its `day` in the list (set 2026-11-11 so each day
    reads a mix of kinds), else one its address picks, so it never moves."""
    return page.get("day") or DAYS[int(hashlib.md5(canon(page["url"]).encode()).hexdigest(), 16) % len(DAYS)]


def all_pages(root):
    return json.loads((root / "sources" / "social" / f"{TOWN}.json").read_text())


def pages_for(run, root):
    """The pages a run reads: busy or not, and never one Facebook hides from logged-out readers, nor one with
    `skip` (why): a page that only advertises stays on the list, so the monthly accounts check doesn't offer it
    again and its place keeps the link, but is never read (Jesse, 2026-11-11). Nor one marked `mirror`: its place
    posts the same on its other channel, which is read instead; its Events tab still is (Jesse, 2026-11-15, BP app
    watch-every-place 26: 73% of two-channel places' Instagram posts were their Facebook posts word for word)."""
    return [p for p in all_pages(root) if p["busy"] == (run == "busy") and not p.get("hidden") and not p.get("skip")
            and not p.get("mirror")]


def events_tab(url):
    return url.rstrip("/") + "/upcoming_hosted_events"


def search_pages():
    """The town's Facebook events searches as pages of their own: the words searches (the town file's
    facebook_events_search, one query or a list; 2026-11-08: Collegeville too) and Facebook's own events page for the town (facebook_events_explore,
    `events/explore/<town>/<Facebook city id>`, the location-based list; 2026-11-08: 20 events for 20 cents,
    one of them in the words search, 8 in town and new). Their events are hosted by places the list may not
    know (2026-11-03: a band at La Playette, a parish craft fair), so each is named for its host. The words searches
    are read on Mondays, the town's events page on Mondays and Saturdays (Jesse, 2026-11-15, BP app watch-every-place
    26: it found a new Event for 4 cents, a third of them under a week ahead; Collegeville's words search left the town
    file, 16 of its 28 events were past; St. Joseph's left on 2026-11-17, 36 of its 43 past)."""
    town, pages = TOWNS[TOWN], []
    queries = town.get("facebook_events_search") or []
    for q in ([queries] if isinstance(queries, str) else queries):
        pages.append({"entry_id": "", "name": f"Facebook events search: {q}", "kind": "search", "busy": False,
                      "url": "https://www.facebook.com/events/search/?q=" + quote(q), "day": SEARCH_DAYS[0]})
    if town.get("facebook_events_explore"):
        pages += [{"entry_id": "", "name": "Facebook events page for the town", "kind": "search", "busy": False,
                   "url": town["facebook_events_explore"], "day": d} for d in SEARCH_DAYS]
    return pages


def rereads(db, today):
    """Every upcoming Event linked to a Facebook event (its own listing or a mention), as pages: REREAD_DAY's search task
    reads again those that start after it (sync_tasks), and a check names the rows it reads by all of them (BP app
    watch-every-place 24; Jesse, 2026-11-14: "check for updates on events and changes in description or new images"): a
    cent each read. A page is named for the host that listed the Event, its own source first, so the read keys to the
    same Event (write_judged's fb: id) and takes its new date, time, place, About and cover, or its cancelling. A past or
    cancelled Event isn't read. Each page's `starts` is its latest Event's start, "2026-11-21T09:00", or the day's end
    with no time. With no `db`, the database keys in the environment."""
    from write_judged import parse_clock
    if db is None:
        from run import Supabase
        db = Supabase()
    rows = db.rest("GET", "event_mentions?select=source_name,source_url,club_events!inner(source_name,place_entry_id,"
                          f"event_date,start_time)&source_url=like.{quote('*facebook.com/events/*')}"
                          "&club_events.status=eq.approved&club_events.kind=eq.event&club_events.cancelled_at=is.null"
                          f"&club_events.event_date=gte.{today}")
    out = {}
    for r in rows:
        number, e = FB_EVENT.search(r.get("source_url") or ""), r.get("club_events") or {}
        if not number:
            continue
        clock = parse_clock(e.get("start_time"))
        starts = f"{e.get('event_date')}T{clock.strftime('%H:%M') if clock else '24:00'}"
        if number[1] not in out or r["source_name"] == e.get("source_name"):
            out[number[1]] = {"entry_id": e.get("place_entry_id") or "", "name": r["source_name"], "kind": "search",
                              "busy": False, "reread": True, "url": f"https://www.facebook.com/events/{number[1]}/",
                              "day": REREAD_DAY, "starts": max(starts, out.get(number[1], {}).get("starts", ""))}
        else:
            out[number[1]]["starts"] = max(starts, out[number[1]]["starts"])
    return [p for _, p in sorted(out.items())]


def listing(row):
    """What a Facebook event's own page says that the app keeps beside its Event (club_events.source_words): its words
    and its cover, each as a short fingerprint, "words.cover". A change in the words gives the Event its newest About,
    and a new cover gets the photo picker's look (writer_wins; BP app watch-every-place 24). A cover is known by its
    file name: its address's signature changes on every read."""
    words = " ".join(str(row.get("description") or "").split())
    cover = urlsplit(str(row.get("imageUrl") or "")).path.rsplit("/", 1)[-1]
    short = lambda text: hashlib.sha1(text.encode()).hexdigest()[:10] if text else ""
    return f"{short(words)}.{short(cover)}"


def far_away(loc):
    """A found event whose map position is over NEAR_KM from the town and whose place names neither the
    town nor its ZIP code. Facebook pins some places wrong (the Church of Saint Joseph at 31.95° N), so
    the words win."""
    town = TOWNS[TOWN]
    words = " ".join(str(loc.get(k) or "") for k in ("name", "contextualName", "streetAddress")).lower()
    name = town["display"].lower()
    if any(w in words for w in [name, name.replace("st. ", "saint "), *town.get("zips", [])]):
        return False
    try:
        lat, lng, (s, w, n, e) = float(loc["latitude"]), float(loc["longitude"]), town["bbox"]
    except (KeyError, TypeError, ValueError):
        return False
    mid = math.radians((s + n) / 2)
    return math.hypot((lat - (s + n) / 2) * 111, (lng - (w + e) / 2) * 111 * math.cos(mid)) > NEAR_KM


def actor_input(kind, urls, window):
    """A task's input: the pages, and how far back to read (a UTC time, "2026-11-11T14:30:00", or "16 hours")."""
    if kind == "facebook":
        return {"startUrls": [{"url": u} for u in urls], "resultsLimit": POSTS, "onlyPostsNewerThan": window}
    if kind == "instagram":  # topapi's names; detailed data carries carousels, alt text and tags
        return {"usernames": urls, "resultsLimit": POSTS, "onlyPostsNewerThan": window, "dataDetailLevel": "detailedData",
                "includeVideoViewCount": False}
    if kind == "search":
        return {"startUrls": [{"url": u} for u in urls], "maxEvents": SEARCH_EVENTS}
    if kind == "stories":
        return {"usernames": [m.group(1) for u in urls for m in [re.search(r"instagram\.com/([^/?#]+)", u)] if m],
                "dataToScrape": "stories"}
    # An event already over is skipped and not billed (alfalfa); post_pages drops one anyway
    return {"startUrls": [{"url": events_tab(u)} for u in urls], "maxEvents": 10, "onlyUpcoming": True}


# ---- Apify: the REST API (the network secret, or APIFY_TOKEN), else Composio on a Mac ----

def direct():
    return bool(os.environ.get("APIFY_TOKEN")) or not shutil.which("composio")


def _http(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Content-Type": "application/json", **({"Authorization": f"Bearer {os.environ['APIFY_TOKEN']}"}
                                                                           if os.environ.get("APIFY_TOKEN") else {})})
    with urllib.request.urlopen(req, timeout=60) as r:
        raw = r.read()
        return json.loads(raw) if raw else None  # a delete answers with no body (smooth-mornings 22)


def _composio(slug, args):
    d = composio.execute(slug, args, timeout=120)
    return d.get("data", d) if isinstance(d, dict) else d


def items(dataset):
    if direct():
        out, offset = [], 0
        while True:
            page = _http("GET", f"/datasets/{dataset}/items?clean=true&offset={offset}&limit=1000")
            out += page
            if len(page) < 1000:
                return out
            offset += len(page)
    out, offset = [], 0
    while True:
        d = _composio("APIFY_GET_DATASET_ITEMS", {"datasetId": dataset, "limit": 200, "offset": offset})
        page = d if isinstance(d, list) else d.get("items") or []
        out += page
        if len(page) < 200:
            return out
        offset += len(page)


def limits():
    if direct():
        return _http("GET", "/users/me/limits")["data"]
    return _composio("APIFY_USERS_ME_LIMITS_GET", {})


def api(method, path, body=None):
    """Any Apify call: the REST API in the cloud, Composio's proxy on a Mac. None for a missing record."""
    if direct():
        try:
            return _http(method, path, body)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            raise
    d = composio.proxy(API + path, "apify", method, body)
    if isinstance(d, dict) and d.get("error"):
        if "not-found" in str(d["error"].get("type", "")):
            return None
        raise RuntimeError(f"Apify: {d['error']}")
    return d


def _store_id():
    """The store, found by name with a read and made only the first time: a refused write (an account Apify turned
    off) must not hide the marks, or every check reads days of old runs again (BP app watch-every-place 36)."""
    found = by_name("/key-value-stores").get(STORE)
    return found["id"] if found else api("POST", f"/key-value-stores?name={STORE}")["data"]["id"]


def blocked():
    """Why Apify refuses every run (2026-11-16: "Too many outstanding invoices"), or None. None too when Apify can't
    say, so a check goes on as before."""
    try:
        actors = api("GET", "/users/me")["data"]["effectivePlatformFeatures"]["ACTORS"]
    except Exception:
        return None
    return None if actors.get("isEnabled", True) else actors.get("disabledReason") or "the account is turned off"


def block_line(why):
    return (f"Apify refuses every run: {why}. Facebook and Instagram are read again once that is settled in Apify's "
            "console (Billing)")


def last_read(run):
    rec = api("GET", f"/key-value-stores/{_store_id()}/records/read-{run}")
    return datetime.fromisoformat(rec["finished_at"]) if rec and rec.get("finished_at") else None


def mark_read(run, finished_at):
    api("PUT", f"/key-value-stores/{_store_id()}/records/read-{run}", {"finished_at": finished_at})


def read_missed():
    """The pages Apify came back not available or with nothing for, {page: {misses, why, aside}}, kept in
    the store beside the marks; `aside` is the day a page was set aside."""
    rec = api("GET", f"/key-value-stores/{_store_id()}/records/missed")
    return rec if isinstance(rec, dict) else {}


def save_missed(missed):
    api("PUT", f"/key-value-stores/{_store_id()}/records/missed", missed)


def by_name(path):
    return {x["name"]: x for x in api("GET", f"{path}?limit=1000")["data"]["items"]}


def canon(url):
    return url.rstrip("/").lower()


def next_read(now, day):
    """When `day`'s next weekly read (WEEKLY_AT o'clock) after `now` starts."""
    t = now.astimezone(LOCAL).replace(hour=WEEKLY_AT, minute=0, second=0, microsecond=0)
    t += timedelta(days=(DAYS.index(day) - 1 - t.weekday()) % 7)  # Python counts Monday 0, cron Sunday 0
    return t if t > now else t + timedelta(days=7)


def quarterly_try(now, day):
    """Whether `day`'s next weekly read after `now` falls in the first week of January, April, July or October."""
    t = next_read(now, day)
    return t.day <= 7 and t.month in QUARTER


def monthly_try(now, day):
    """Whether `day`'s next weekly read after `now` falls in a month's first week. By the clock, not the
    date: a 7:30 PM check that starts past midnight is still before it."""
    return next_read(now, day).day <= 7


def page_lists(root, missed=None, now=None, again=()):
    """{(run, kind): pages} for every list: each list's own pages; the weekly Events tabs of the Facebook pages
    marked `events` (their tab lists events), and every Facebook page's in the first week of each quarter (Apify bills
    a cent for each tab read, empty or not: 178 of 193 tabs never listed an event; Jesse, 2026-11-15, BP app
    watch-every-place 26); and the town's events search, with `again` (rereads). A page set aside (`missed`)
    leaves its list for its day's weekly read: a busy page every week, a weekly page in the first week of
    each month; so does a weekly page marked `monthly`, always. With no `now` (finding a row's page), every page. sync_tasks gives each weekly page its day's task."""
    category = {e["id"]: e.get("category") for e in load(root)[0]}
    aside = {u for u, m in (missed or {}).items() if m.get("aside")}
    month = lambda p: bool(now) and monthly_try(now, day_of(p))
    quarter = lambda p: bool(now) and quarterly_try(now, day_of(p))
    out = {}
    for run in ("busy", "weekly"):
        for p in pages_for(run, root):
            p["category"] = category.get(p["entry_id"])
            if p.get("monthly") and now and not month(p):  # it rarely posts anything to use: a month's first week only
                continue  # (Jesse, 2026-11-15, BP app watch-every-place 26)
            if canon(p["url"]) not in aside:
                out.setdefault((run, p["kind"]), []).append(p)
            elif run == "busy" or month(p):
                out.setdefault(("weekly", p["kind"]), []).append(p)
    out[("weekly", "events")] = [dict(p, category=category.get(p["entry_id"])) for p in all_pages(root)
                                 if p["kind"] == "facebook" and not p.get("skip") and (p.get("events") or quarter(p))]
    stories = [dict(p, category=category.get(p["entry_id"])) for p in all_pages(root)
               if p["kind"] == "instagram" and p.get("stories") and not p.get("skip") and not p.get("hidden")]
    if stories:  # `stories` on an Instagram page: its stories too, once a day (STORIES_AT)
        out[("busy", "stories")] = stories
    if search_pages() or again:
        out[("weekly", "search")] = search_pages() + list(again)
    return {k: v for k, v in out.items() if k in ACTORS}


def last_good(task):
    """When a task's last run that succeeded started, or None."""
    got = api("GET", f"/actor-tasks/{task['id']}/runs?desc=true&limit=1&status=SUCCEEDED")["data"]["items"]
    return datetime.fromisoformat(got[0]["startedAt"].replace("Z", "+00:00")) if got else None


def days_began():
    """When the weekly list's days began (setup's store record `days-began`): a day's task that has never
    read reaches back to it, so the first read of each day picks up where the Thursday read left off."""
    rec = api("GET", f"/key-value-stores/{_store_id()}/records/days-began")
    return datetime.fromisoformat(rec["at"]) if rec and rec.get("at") else None


def since(task, began, now):
    """How far back a posts task reads, as a UTC time: OVERLAP before its last good read, so a run that the
    monthly cap, a usage limit or Facebook stopped is read up by the next (POSTS a page at most). A task
    that has never read reaches back to `began`, else a week."""
    at = task and last_good(task)
    if task and task.get("id") and not at:  # a task made again on a new actor keeps the window it was made with until it reads
        kept = (api("GET", f"/actor-tasks/{task['id']}/input") or {}).get("onlyPostsNewerThan")
        if kept:
            return kept
    at = at or began or now - timedelta(days=7)
    return (at - OVERLAP).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")


def sync_tasks(root, missed=None, now=None, again=()):
    """Each task's pages as the lists now have them (page_lists), each weekly page in its day's task
    (`bp-weekly-<day>-<kind>`), and how far back each posts task reads (since); makes a task that is
    missing. Returns {task name: id} of the tasks with pages. An Event in `again` is read on its day when it starts
    after that read: the list is made at the check before it, and Apify bills an event already started too (Nov 21: 8 of
    43; BP app watch-every-place 41). One the town's events page returns too costs nothing more: Apify bills an event
    once a run however many of the run's pages return it (2026-11-16: 103 rows, 103 events; watch-every-place 26)."""
    now = now or datetime.now(timezone.utc)
    read = next_read(now, REREAD_DAY).strftime("%Y-%m-%dT%H:%M")
    again = [p for p in again if p.get("starts", "~") >= read]
    tasks, ids, began = by_name("/actor-tasks"), {}, days_began()
    for (run, kind), pages in page_lists(root, missed, now, again).items():
        actor, cap = ACTORS[(run, kind)]
        shares = {None: pages} if run == "busy" else {}
        for p in ([] if run == "busy" else pages):
            shares.setdefault(day_of(p), []).append(p)
        for day, share in shares.items():
            name = task_name(run, kind, day)
            window = since(tasks.get(name), began, now) if kind in ("facebook", "instagram") else None
            body = {"input": actor_input(kind, [p["url"] for p in share], window),
                    "options": {"timeoutSecs": 600, "maxTotalChargeUsd": cap}}
            ids[name] = put_task(tasks, name, actor, body)
    # ponytail: a day's task left with no pages keeps its last ones until setup deletes it
    return ids


def on_actor(task, actor):
    """Whether a task (by_name's record) runs `actor` ("user~name"); one whose record names no actor counts as yes."""
    return not task.get("actUsername") or f"{task['actUsername']}~{task.get('actName')}" == actor


def put_task(tasks, name, actor, body):
    """Updates the task `name` (`tasks`: by_name's), or makes it; its id. A task on another actor is made again, since
    Apify keeps a task's actor, and setup points the schedules at the new id. Run setup right after a check, so no run of
    the old task waits unread (sourcing-costs 02)."""
    t = tasks.get(name)
    if t and not on_actor(t, actor):
        api("DELETE", f"/actor-tasks/{t['id']}")
        t = None
    if t:
        api("PUT", f"/actor-tasks/{t['id']}", body)
        return t["id"]
    return api("POST", "/actor-tasks", {"actId": actor, "name": name, **body})["data"]["id"]


def setup(now=None):
    """The tasks and schedules as the list has them. The first setup with the weekly days starts them where
    the last weekly check left off (days_began); a busy or weekly task or schedule the list no longer has is
    deleted, never one whose runs no check has read yet. `now` is the selftest's: its day decides whose Events tab
    is read (every Facebook page's in a quarter's first week)."""
    root, now = find_root(), now or datetime.now(timezone.utc)
    if not days_began():
        began = last_read("weekly") or now
        api("PUT", f"/key-value-stores/{_store_id()}/records/days-began", {"at": began.isoformat()})
        print(f"[social] the weekly days begin where the last weekly check left off: {began.astimezone(LOCAL):%a %b %-d %-I:%M %p}")
    try:
        again = rereads(None, now.astimezone(LOCAL).date())
    except (Exception, SystemExit) as e:  # no database keys here (Supabase() exits): the next check's prepare adds them
        again = []
        print(f"[social] the Events to read again are unread ({e}); the next check's prepare adds them to the search tasks")
    ids = sync_tasks(root, read_missed(), now, again)
    have, made = by_name("/schedules"), set()
    for name, cron, run in SCHEDULES:
        prefix = "bp-busy-" if run == "busy" else name + "-"
        actions = [{"type": "RUN_ACTOR_TASK", "actorTaskId": tid} for n, tid in ids.items()
                   if n.startswith(prefix) and (not n.endswith("-stories") or name == STORIES_AT)]
        if not actions:
            continue
        body = {"name": name, "cronExpression": cron, "timezone": "America/Chicago", "isEnabled": True,
                "isExclusive": True, "actions": actions}
        if name in have:
            api("PUT", f"/schedules/{have[name]['id']}", body)
        else:
            api("POST", "/schedules", body)
        made.add(name)
        print(f"[social] schedule {name}: {cron} Chicago, {len(actions)} tasks")
    for name, s in have.items():  # a schedule the days replaced (the Thursday read's `bp-weekly`) first, then its tasks
        if re.match(r"bp-(busy|weekly)", name) and name not in made:
            api("DELETE", f"/schedules/{s['id']}")
            print(f"[social] schedule {name}: deleted")
    for name, t in by_name("/actor-tasks").items():
        if re.match(r"bp-(busy|weekly)-", name) and name not in ids:
            ran, mark = (t.get("stats") or {}).get("lastRunStartedAt"), last_read(name.split("-")[1])
            if ran and (not mark or datetime.fromisoformat(ran.replace("Z", "+00:00")) > mark):
                print(f"[social] task {name}: kept, its last run is not read yet; run setup again after the next check")
                continue
            api("DELETE", f"/actor-tasks/{t['id']}")
            print(f"[social] task {name}: deleted")
    for run in ("busy", "weekly"):
        if not last_read(run):  # the first setup: start from now, never from runs made before it
            mark_read(run, now.isoformat())


def runs_since(run, mark, now, give_up, stop=None):
    """{kind: [finished runs]} of a run's tasks since the mark, waiting until `give_up` (time.time())
    for one that started within the last 90 minutes and is still going, or until the part's `stop`.
    Runs older than LOOKBACK are never read."""
    tasks = {n: x for n, x in by_name("/actor-tasks").items() if n.startswith(f"bp-{run}-")}
    floor = max(mark, now - LOOKBACK[run]) if mark else now - LOOKBACK[run]
    while True:
        out, waiting = {}, []
        for name, task in tasks.items():
            for r in api("GET", f"/actor-tasks/{task['id']}/runs?desc=true&limit=30")["data"]["items"]:
                started = datetime.fromisoformat(r["startedAt"].replace("Z", "+00:00"))
                if r["status"] in DONE and r.get("finishedAt"):
                    if datetime.fromisoformat(r["finishedAt"].replace("Z", "+00:00")) > floor:
                        out.setdefault(name.rsplit("-", 1)[1], []).append(r)  # bp-busy-facebook, bp-weekly-mon-facebook
                elif now - started < timedelta(minutes=90):
                    waiting.append(name)
        if not waiting or time.time() > give_up or late(stop):
            return out, waiting
        time.sleep(15)


# ---- posts become pages, the way the cheap model reads them ----

def posted_at(stamp):
    """A post's own time as ISO for board_items.posted_at (BP app town-feed 70), from Facebook's or Instagram's ISO text
    or a number of seconds; None when it can't be read, so a bad stamp never reaches the database."""
    try:
        t = (datetime.fromtimestamp(stamp, timezone.utc) if isinstance(stamp, (int, float)) and not isinstance(stamp, bool)
             else datetime.fromisoformat(str(stamp).replace("Z", "+00:00")))
    except (TypeError, ValueError, OverflowError, OSError):
        return None
    return t.isoformat() if t.tzinfo else None


def when_text(stamp):
    try:
        t = datetime.fromisoformat(str(stamp).replace("Z", "+00:00")).astimezone(LOCAL)
    except ValueError:
        return str(stamp)
    return f"{t:%A, %B} {t.day} at {t:%-I:%M %p}"


def needs_pictures(text):
    """A caption too short to say much, or with no time of day in it: its pictures get read."""
    text = text or ""
    return len(text.split()) < SHORT_WORDS or not CLOCK.search(text)


def picture_urls(kind, row, most=PICTURES):
    """A post's pictures, at most `most` (PICTURES unless asked), as Apify saved them: Facebook's `media` (a video's
    is its still), Instagram's `displayUrl` then a carousel's `images` and `childPosts`. With
    Meta's own description of each where it has one ("May be an image of text that says …")."""
    if kind == "facebook":
        got = [((m.get("photo_image") or {}).get("uri") or m.get("thumbnail"), m.get("ocrText"))
               for m in row.get("media") or [] if isinstance(m, dict)]
    else:
        got = ([(row.get("displayUrl"), row.get("alt"))]
               + [(u.get("url") if isinstance(u, dict) else u, None) for u in row.get("images") or []]
               + [(c.get("displayUrl"), c.get("alt")) for c in row.get("childPosts") or [] if isinstance(c, dict)])
    out, seen = [], set()
    for url, about in got:
        key = urlsplit(url).path if isinstance(url, str) else None
        if key and url.startswith("http") and key not in seen:  # one picture under two signed addresses
            seen.add(key)
            out.append({"url": url, "about": (about or "").strip()})
    return out[:most]


def picture_tokens(w, h):
    return math.ceil(w * h / 750)


def fetch_picture(url, dest):
    """One picture to dest as a JPEG, its long side at most LONG_SIDE; its (w, h)."""
    from PIL import Image, ImageOps  # here alone, so spend, done and setup run without Pillow
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as r:
        data = r.read(15_000_000)
    im = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
    im.thumbnail((LONG_SIDE, LONG_SIDE))
    im.save(dest, "JPEG", quality=88)
    return im.size


def add_pictures(pages, folder, fetch=fetch_picture, stop=None, counts=None):
    """Every page with pictures gets them downloaded and named at its end, for the cheap model
    to open. A picture that won't download is a line in the summary, and its page keeps Meta's
    description. Returns the counts for the cost line, added to an earlier part's `counts`; a page
    not reached by the part's `stop` keeps its `pictures` for the next part."""
    folder.mkdir(parents=True, exist_ok=True)
    c = counts or {"read": 0, "posts": 0, "tokens": 0, "failed": []}
    for p in pages:
        if not p.get("pictures") or late(stop):
            continue
        lines = []
        for i, pic in enumerate(p.pop("pictures"), 1):
            dest = folder / f"{p['file']}-{i}.jpg"
            try:
                w, h = fetch(pic["url"], dest)
                c["read"], c["tokens"] = c["read"] + 1, c["tokens"] + picture_tokens(w, h)
                lines.append(f"Picture {i}: {dest}")
            except Exception as e:
                c["failed"].append(f"{p['name']} {p['file']} picture {i}: {e}")
            if pic["about"]:
                lines.append(f"Meta's own description of picture {i}: {pic['about']}")
        if any(ln.startswith("Picture ") for ln in lines):
            c["posts"] += 1
            lines.insert(0, "The post's caption doesn't say much, so its pictures come with it. Open each "
                            "picture below with the Read tool and read every word on it: those words are "
                            "part of this post.")
        if lines:
            p["text"] += "\n\n" + "\n".join(lines)
    return c


def pictures_line(pics):
    """One line for the answer: what reading pictures added to this check's cost."""
    if not pics or not pics.get("read"):
        return "[social] pictures: none read" + (f" ({len(pics['failed'])} would not download)" if pics and pics.get("failed") else "")
    m = pics["tokens"] / 1e6
    return (f"[social] pictures: {pics['read']} read on {pics['posts']} posts with a short caption or no time "
            f"({pics['tokens']:,} picture tokens): about ${m * CHEAP_PER_M:.3f} for the cheap model, and up to "
            f"${m * JUDGE_PER_M:.3f} more if the judge opens every one, on the Claude plan; nothing on Apify"
            + (f"; {len(pics['failed'])} would not download" if pics["failed"] else ""))


def src_of(row):
    """The page an Apify row came from, as its list's address would be written (canon)."""
    src = canon(row.get("inputUrl") or row.get("facebookUrl") or row.get("input") or "")  # "input": an events row's error
    return src or (f"https://www.instagram.com/{row['ownerUsername'].lower()}" if row.get("ownerUsername") else "")


def page_of(src, by_url):
    return by_url.get(src) or next((p for u, p in by_url.items() if u and u in src), None)


def run_pages(run_id):
    """The pages an Apify run was given, from its own input (a schedule's run carries the task's
    pages as they were when it started)."""
    got = api("GET", f"/actor-runs/{run_id}/key-value-store/records/INPUT") or {}
    urls = ([u.get("url") if isinstance(u, dict) else u for u in got.get("startUrls") or []]
            + list(got.get("username") or []) + list(got.get("usernames") or []))
    return [canon(u) for u in urls if isinstance(u, str)]


def tally(reads, missed, today, weekly=()):
    """Each page the posts runs read, oldest run first: read when a row of it is a post or says it
    posted nothing new (`no_items`: most busy pages, most reads); missed when Apify says it is not
    available, or gives no row for it at all (Sal's, every read in October). run.failing decides: ASIDE_AFTER
    misses in a row set a page aside; a good read brings it back. A run that missed more than half its pages (Facebook
    blocking Apify, a run stopped at its cap) counts against none. A page of the `weekly` list (canon addresses)
    that read fine with nothing new QUIET_AFTER reads in a row is set aside as quiet: read in the first week of
    each month, and back with its first new post (Jesse, 2026-11-11). `reads`: (finished, pages, rows, what) per
    run. A run whose actor writes no row for a page with nothing new (a fifth item, True: every actor but EMPTY_ROWS)
    reads every page it names no fault for. Returns the new state, the pages set aside and back, and a line per run not
    counted."""
    state, aside, back, uncounted = {u: dict(m) for u, m in missed.items()}, [], [], []
    for _, pages, rows, what, *quiet_ok in sorted(reads, key=lambda x: x[0]):
        found, posted, why, given = set(), set(), {}, {p: p for p in pages}
        for r in rows:
            u = page_of(src_of(r), given)
            if u and r.get("error") and r["error"] != "no_items":
                why[u] = r["error"]
            elif u:
                found.add(u)
                if not r.get("error"):
                    posted.add(u)
        if quiet_ok and quiet_ok[0]:
            found |= set(pages) - set(why)
        counted = (len(pages) - len(found & set(pages))) * 2 <= len(pages)
        if not counted:
            uncounted.append(f"{what}: {len(pages) - len(found & set(pages))} of {len(pages)} pages not read, not counted")
        for u in pages:
            m = state.get(u, {})
            if u in weekly and u in found and u not in posted:  # read fine, nothing new
                quiet = m.get("quiet", 0) + 1
                if m.get("aside") and m.get("quiet"):  # quiet already: stays aside until it posts
                    state[u] = dict(m, quiet=quiet)
                    continue
                if m.get("aside"):  # set aside for misses, and read again
                    back.append(u)
                if quiet >= QUIET_AFTER:
                    state[u] = {"quiet": quiet, "why": "no new posts", "aside": str(today)}
                    aside.append(u)
                else:
                    state[u] = {"quiet": quiet}
                continue
            misses, happened = failing(m.get("misses", 0), m.get("aside"), u in found, counted)
            if happened in ("clear", "back"):
                back += [u] if happened == "back" else []
                state.pop(u, None)
            elif happened in ("missed", "set"):
                m = {"misses": misses, "why": why.get(u, "nothing back")}
                if happened == "set":
                    m["aside"] = str(today)
                    aside.append(u)
                state[u] = m
    return state, aside, back, uncounted


def aside_lines(state, aside, back, lists):
    """The answer's words: each page the check it is set aside and the check it is back."""
    named = {canon(p["url"]): p for pages in lists.values() for p in pages}
    name = lambda u: f"{named[u]['name']}'s {named[u]['kind'].title()} {u}" if u in named else u
    weekday = lambda u: dict(zip(DAYS, ("Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday",
                                        "Saturday")))[day_of(named[u])] if u in named else "its day"
    retry = lambda u: (f"every {weekday(u)}" if named.get(u, {}).get("busy")
                       else f"on the first {weekday(u)} of each month")
    said = lambda u: (f"no new posts {state[u]['quiet']} weekly reads in a row; off its weekly list, read {retry(u)}"
                      if state[u].get("quiet") else
                      f"{state[u]['why'].replace('_', ' ')} {ASIDE_AFTER} reads in a row; off its paid list, tried {retry(u)}")
    return ([f"Set aside: {name(u)}: {said(u)}" for u in aside]
            + [f"Back: {name(u)}: read again, back on its list" for u in back])


def ig_page(user, by_url):
    """The watched page of an Instagram account, by its exact handle (page_of's "inside" match would take
    instagram.com/joetown for joetownsmash)."""
    user = str(user or "").strip().lstrip("@").lower()
    return user and (by_url.get(canon(f"https://www.instagram.com/{user}")) or by_url.get(canon(f"https://instagram.com/{user}")))


def collabs(row, host, by_url):
    """The registry places an Instagram collab post was made with besides its host (BP app town-feed 58): its
    co-authors and its owner, each a watched page, never the host's own place; 2 at most (club_events'
    collab_entry_ids). A plain @mention or a tagged account is no collab: they credit photographers and fans."""
    users = [c.get("username") for c in row.get("coauthorProducers") or [] if isinstance(c, dict)] + [row.get("ownerUsername")]
    out = []
    for u in users:
        p = ig_page(u, by_url)
        if p and p.get("entry_id") and p["entry_id"] != host.get("entry_id") and p["entry_id"] not in out:
            out.append(p["entry_id"])
    return out[:2]


def story_picture(row):
    """A story's one picture (a video's is its still), the largest Apify saved."""
    if row.get("imageUrl"):  # memo23 gives one picture
        return [{"url": row["imageUrl"], "about": ""}]
    got = [c for c in (row.get("image_versions2") or {}).get("candidates") or [] if isinstance(c, dict) and c.get("url")]
    best = max(got, key=lambda c: (c.get("width") or 0) * (c.get("height") or 0), default=None)
    return [{"url": best["url"], "about": ""}] if best else []


def story_shares(row):
    """The posts a story shares, as links: most of a town account's stories pass on a place's own post."""
    codes = ([m.get("media_code") for m in row.get("story_feed_media") or [] if isinstance(m, dict)]
             + [m.get("shortCode") for m in row.get("sharedPosts") or [] if isinstance(m, dict)])  # memo23's
    return [f"https://www.instagram.com/p/{c}/" for c in codes if c]


def story_tags(row):
    """The accounts a story tags (its @ stickers), less its own."""
    own = str(row.get("username") or row.get("sourceUsername") or "").lower()
    out = []
    for m in (row.get("reel_mentions") or []) + (row.get("mentions") or []):  # memo23's: {"username": ...}
        m = m if isinstance(m, dict) else {"username": m}
        u = str(((m or {}).get("user") or m or {}).get("username") or "").lower()
        if u and u != own and u not in out:
            out.append(u)
    return out


def story_links(row):
    """A story's link stickers, as the page they open: Instagram's l.instagram.com wrapper and Facebook's click id off."""
    out = []
    memo23 = [{"story_link": {"url": x} if isinstance(x, str) else x} for x in row.get("links") or []]
    for s in (row.get("story_link_stickers") or []) + memo23:
        link = (s or {}).get("story_link") or {}
        url = link.get("url") or ""
        if "l.instagram.com" in url:
            url = (parse_qs(urlsplit(url).query).get("u") or [""])[0]
        url = re.sub(r"[?&]fbclid=[^&#]*", "", url or ("https://" + link["display_url"] if link.get("display_url") else ""))
        if url.startswith("http") and url not in out:
            out.append(url)
    return out


def story_text(row, who, shared, links):
    when = when_text(row["takenAt"] if row.get("takenAt") else datetime.fromtimestamp(row.get("taken_at") or 0, timezone.utc).isoformat())
    lines = [f"{who} shared this in its Instagram story on {when}. A story's words are on its picture. When it passes on "
             "another account's post, that account's @name is on the picture, and the post is that place's."]
    if shared:
        lines.append(f"It shares this post: {', '.join(shared)}")
    if story_tags(row):
        lines.append(f"It tags: {', '.join('@' + t for t in story_tags(row))}")
    if links:
        lines.append(f"Its link: {', '.join(links)}")
    return "\n".join(lines)


def post_pages(kind, rows, by_url):
    """Apify's rows as pages: one post each, with who posted it, where and when. An empty row
    (a page with nothing new, hidden, gone) is no page; a hidden one is reported. A post whose
    caption needs its pictures carries their addresses under `pictures`, for add_pictures; one
    with no caption but a picture is a page too, since its words may all be on the picture. A post that is
    the place's own (an Instagram one owned by a watched page, else any) keeps its caption under `words`,
    for its News page (BP app town-feed 65): someone else's post on the page (MIAC's on CSB's) keeps none. A
    Facebook event keeps its When line and About there too, saved with its Events' mentions for the time-slot step
    (event-schedule 01) and the feed judge (backlog 96)."""
    pages, hidden = [], []
    for r in rows:
        posted = None  # only a post's own time is kept (town-feed 70); a story or an event page has none
        src = src_of(r)
        page = page_of(src, by_url)
        if kind == "search" and r.get("id"):  # an Event the search found that is read again: its host's listing (rereads)
            page = by_url.get(canon(f"https://www.facebook.com/events/{r['id']}")) or page
        if kind == "instagram":  # a collab post shows on each author's page: its owner hosts it, read from either
            page = ig_page(r.get("ownerUsername"), by_url) or page
        who = page["name"] if page else f"A {TOWNS[TOWN]['display']} place"
        if r.get("error"):
            # "no_results" is a page's events tab listing none: each of Oct 29's 20 read fine as posts.
            if r["error"] not in ("no_items", "no_results"):
                hidden.append(f"{page['name'] if page else src}: {r['error']}")
            continue
        if kind in ("events", "search"):
            text = r.get("description") or ""
            # Its When and About, read again Saturdays (rereads). The When carries the end its host set, which the feed
            # judge took out as never given while it saw only the About (BP app backlog 96).
            when = r.get("dateTimeSentence") or ""  # Chicago's words; a raw UTC stamp would read as a wrong start
            words = ((f"When: {when}\n\n" if when else "") + text.strip()[:WORDS_MAX]).strip()
            loc = r.get("location") if isinstance(r.get("location"), dict) else {}
            where = loc.get("name") if loc else r.get("location")
            # An Event read again (rereads) is its host's listing, as a tab's is; one found by the search is named for
            # its host.
            found = kind == "search" and not (page or {}).get("reread")
            if found:
                hosts = [o["name"] for o in r.get("organizators") or [] if isinstance(o, dict) and o.get("name")]
                if r.get("isPast") or far_away(loc) or not hosts or PRIVATE_DAY.search(r.get("name") or ""):
                    continue
                who = hosts[0]
            elif r.get("isPast"):
                continue
            lead = (f"Found by searching Facebook's events for {TOWNS[TOWN]['display']}. Hosted by {', '.join(hosts)}."
                    if found else f"{who} lists this event on its Facebook page.")
            body = (f"{lead}\n"
                    f"Event: {r.get('name') or r.get('title') or ''}\nWhen: {when or r.get('utcStartDate') or r.get('startDate') or ''}\n"
                    f"Where: {where or ''}\n\n{text}")
            pid, url, pics = r.get("id") or r.get("eventId") or r.get("url"), r.get("url"), []
            if r.get("isCanceled"):
                # Never to the models: a line for the writer, which marks the Event its host listed there cancelled
                # (write_judged's "cancelled" line; until 2026-11-14 a tab's cancelled event was judged as a live one).
                if page and pid and url:
                    pages.append({"file": f"cancelled-{pid}", "cancelled": True, "name": who, "url": url})
                continue
        elif kind == "stories":
            page = ig_page(r.get("username") or (r.get("user") or {}).get("username") or r.get("sourceUsername"), by_url) or page
            who = page["name"] if page else who
            pics, shared, links = story_picture(r), story_shares(r), story_links(r)
            if not pics:  # a story is its picture
                continue
            body = story_text(r, who, shared, links)
            pid, url, words = r.get("pk") or r.get("mediaPk") or r.get("id"), (shared + links or [None])[0], ""
        else:
            text = (r.get("text") if kind == "facebook" else r.get("caption")) or ""
            pics = picture_urls(kind, r) if needs_pictures(text) else []
            if not text.strip() and not pics:
                continue
            stamp = r.get("time") or r.get("timestamp")
            posted = posted_at(stamp)
            body = (f"{who} posted this on {kind.title()} "
                    f"on {when_text(stamp)}:\n\n{text.strip() or '(no caption)'}")
            pid, url = r.get("postId") or r.get("id") or r.get("shortCode"), r.get("url")
            own = kind == "facebook" or not r.get("ownerUsername") or ig_page(r.get("ownerUsername"), by_url)
            words = text.strip()[:WORDS_MAX] if own else ""
        if not page or not pid:
            continue
        made_with = collabs(r, page, by_url) if kind == "instagram" else []
        # A tab's read and a read again of one Facebook event share a page, so a check judges it once.
        pages.append({"file": f"{'events' if kind == 'search' and page.get('reread') else kind}-{pid}",
                      "url": url or page["url"], "entry_id": page["entry_id"],
                      "name": who if kind == "search" else page["name"], "category": page.get("category"), "trust": "official", "text": body,
                      **({"pictures": pics} if pics else {}), **({"collabs": made_with} if made_with else {}),
                      **({"words": words} if words else {}), **({"posted": posted} if posted else {}),
                      **({"listing": listing(r)} if kind in ("events", "search") else {})})
    return pages, hidden


def fb_key(url):
    """A Facebook page's handle or number, lowercased: one page under its name, under profile.php?id=, or under
    /people/<name>/<number> or /pages/<name>/<number> (known by the number)."""
    m = re.search(r"facebook\.com/(?:(?:people|pages)/[^/?#]+/(?=\d)|profile\.php\?(?:.*&)?id=)?([^/?#&]+)", url or "")
    return m.group(1).lower() if m else ""


def unlisted_hosts(rows, pages):
    """Every page that hosts or co-hosts a found Event (an Events tab's or the town search's rows) that the page list
    lacks, as "Name url", once each (BP app watch-every-place 34: Jeanne B's Tours hosted Events the search found for
    weeks and was never read). One of a past Event, a family's own day or an Event far from town is none, nor a group (ADR-020: never read). The routine
    names them; a page joins the list when two separate agent checks agree it is a place's own, in or serving the town."""
    known = {fb_key(p["url"]) for p in pages if p["kind"] == "facebook"} - {""}
    out = []
    for r in rows:
        loc = r.get("location") if isinstance(r.get("location"), dict) else {}
        if r.get("error") or r.get("isPast") or far_away(loc) or PRIVATE_DAY.search(r.get("name") or ""):
            continue
        for o in r.get("organizators") or []:
            if not isinstance(o, dict) or not o.get("url") or not o.get("name") or "/groups/" in o["url"]:
                continue
            if {fb_key(o["url"]), str(o.get("id") or "").lower()} & known:
                continue
            line = f"{o['name']} {o['url'].rstrip('/')}"
            if line not in out:
                out.append(line)
    return out


def one_page_each(posts):
    """One page per post: overlapping windows read a post twice. A Facebook event read again as its host's listing
    (`events-<id>`) also stands for the search's copy of it (`search-<id>`, named for its organizer), so the judge
    reads one page and the writer one start for it (the 2026-11-14 review)."""
    hosts = {p["file"].split("-", 1)[1] for p in posts if p["file"].startswith("events-")}
    seen, unique = set(), []
    for p in posts:
        if p["file"] not in seen and not (p["file"].startswith("search-") and p["file"].split("-", 1)[1] in hosts):
            seen.add(p["file"]), unique.append(p)
    return unique


def prepare(run, now):
    """In timed parts, as morning.py's: the wait for an Apify run still going and the pictures'
    downloads stop after the part's minutes and say "run again", and social-part.json carries the check to
    the next part."""
    root, out, today, check, stop = find_root(), run.folder, run.today, run.check, run.stop
    why = blocked()
    if why:  # nothing new can exist: say why, and read no old run again (BP app watch-every-place 36)
        return print(f"[social] FAILED {block_line(why)}\n[social] nothing read or marked: answer with the line above and stop")
    state, part = run.begin("social-part.json", {"failed": [], "give_up": time.time() + WAIT})
    if state == "busy":
        return print("[social] another prepare is still running in this copy: let it finish, and start no second one")
    if state == "prepared":
        print("[social] prepared already: nothing read again")  # run again after it was done; never start over
        return say_prepared(run.summary(), out)
    saved = part.saved
    if state == "new":
        try:
            saved["missed"] = read_missed()
        except Exception as e:  # every page read this time, and none counted
            saved["missed"], _ = None, saved["failed"].append(f"set-aside pages unreadable: {e}")
        try:
            saved["again"] = rereads(run.db, today)
        except (Exception, SystemExit) as e:  # no database keys (a dry run on a Mac): the next check's prepare adds them
            saved["again"], _ = [], saved["failed"].append(f"Events to read again unread: {e}")
        try:
            sync_tasks(root, saved["missed"], now, saved["again"])  # the next run reads the list as it is now
        except Exception as e:
            saved["failed"].append(f"task pages not refreshed: {e}")
        day = DAYS[(now.astimezone(LOCAL).weekday() + 1) % 7]  # a weekly check reads its day's share
        saved["listed"] = sum(1 for (r, k), v in page_lists(root, saved["missed"], now, saved["again"]).items()
                              if r == check and k != "stories"
                              for p in v if check == "busy" or day_of(p) == day)
        try:
            mark = last_read(check)
        except Exception as e:  # the store unreadable: the last LOOKBACK of runs, and say so
            mark, _ = None, saved["failed"].append(f"last read unreadable ({e}); reading every run of the last {LOOKBACK[check].days} days")
        saved["mark"] = mark and mark.isoformat()
    now = datetime.fromisoformat(saved.setdefault("now", now.isoformat()))  # every part by the first part's clock
    lists, failed = page_lists(root, None, None, saved.get("again") or ()), saved["failed"]
    mark = saved["mark"] and datetime.fromisoformat(saved["mark"])
    if "posts" not in saved:
        found, waiting = runs_since(check, mark, now, saved["give_up"], stop)
        if waiting and time.time() <= saved["give_up"]:  # the part's time is spent first
            part.save()
            return print(f"[social] run again: {', '.join(waiting)} still running on Apify")
        failed += [f"{n} still running after 8 minutes; its posts wait for the next check" for n in waiting]

        posts, cost, until, reads, story_usd = [], 0.0, mark, [], 0.0
        for kind, runs in found.items():
            # Every page of its kind, either list: a run may carry a page set aside or back since.
            by_url = {canon(p["url"]): p for (_, k), ps in lists.items() if k == kind for p in ps}
            if kind == "events":  # every Facebook page: a first-week run carries them all
                every = {canon(p["url"]): p for p in all_pages(root) if p["kind"] == "facebook"}
                by_url = {events_tab(u): p for u, p in every.items()} | every
            for r in runs:
                cost += float(r.get("usageTotalUsd") or 0)
                story_usd += float(r.get("usageTotalUsd") or 0) if kind == "stories" else 0
                finished = datetime.fromisoformat(r["finishedAt"].replace("Z", "+00:00"))
                until = max(until, finished) if until else finished
                rows = items(r["defaultDatasetId"])
                got, hidden = post_pages(kind, rows, by_url)
                posts += got
                if kind == "events":  # a quarter's read of every tab: name one that lists events and isn't marked
                    tabs = saved.setdefault("tabs", [])
                    tabs += [t for x in rows if not x.get("error") for p in [page_of(src_of(x), by_url)]
                             if p and not p.get("events") for t in [f"{p['name']} {p['url']}"] if t not in tabs]
                if kind in ("events", "search"):  # a posts page Apify can't read is named once, set aside (tally)
                    failed += [f"{kind}: {h}" for h in hidden]
                    hosts = saved.setdefault("hosts", [])  # a found Event's host the list lacks (watch-every-place 34)
                    hosts += [h for h in unlisted_hosts(rows, all_pages(root)) if h not in hosts]
                elif kind != "stories" and r["status"] == "SUCCEEDED" and saved.get("missed") is not None:  # a day with no story is no miss
                    reads.append((r["finishedAt"], run_pages(r["id"]), rows,
                                  f"{kind} run at {finished.astimezone(LOCAL):%a %-I:%M %p}", r.get("actId") not in EMPTY_ROWS))
                    if (check == "busy" and not rows and r["status"] == "SUCCEEDED" and r.get("actId") not in EMPTY_ROWS):
                        # The canary: the busy list posts every day (14 Facebook and 32 Instagram posts on Nov 28), so a
                        # read with none at all is an actor gone wrong, not a quiet town (sourcing-costs 02)
                        failed.append(f"{kind} run at {finished.astimezone(LOCAL):%a %-I:%M %p}: no posts at all from the busy "
                                      f"list; the actor may be broken (switch back: OFFICIAL in social.py)")
                if r["status"] != "SUCCEEDED":
                    failed.append(f"{kind} run {r['id']} at {finished.astimezone(LOCAL):%a %-I:%M %p}: {r['status']}")
        unique = one_page_each(posts)
        if saved.get("missed") is not None:  # saved by `done` with the mark, so a check that stops early counts nothing
            weekly = {canon(p["url"]) for (r, _), ps in lists.items() if r == "weekly" for p in ps if not p.get("busy")}
            missed, aside, back, uncounted = tally(reads, saved["missed"], today, weekly)
            saved.update(missed=missed, aside=aside_lines(missed, aside, back, lists))
            failed += uncounted
        saved.update(posts=unique, cost=cost, until=until and until.isoformat(), runs=sum(len(v) for v in found.values()),
                     stories=round(story_usd, 3) if "stories" in found else None)
    posts = [p for p in saved["posts"] if not p.get("cancelled")]
    cancels = [p for p in saved["posts"] if p.get("cancelled")]
    pics = add_pictures(posts, out / "pictures", fetch_picture, stop, saved.get("pics"))
    if any(p.get("pictures") for p in posts):
        saved["pics"] = pics
        part.save()
        return print(f"[social] run again: {sum(bool(p.get('pictures')) for p in posts)} posts' pictures still to read")
    failed = failed + [f"picture not downloaded: {f}" for f in pics["failed"]]
    cost, runs = saved["cost"], saved["runs"]
    until = saved["until"] and datetime.fromisoformat(saved["until"])
    for i, text in enumerate(layout(posts, today, TOWNS[TOWN]["display"]), 1):
        (out / "batches" / f"batch-{i}.txt").write_text(text)
    (out / "pages.json").write_text(json.dumps([{k: v for k, v in p.items() if k != "text"} for p in posts], indent=1))
    # A cancelled Facebook event skips the models: save hands its line straight to the writer.
    (out / "feeds.jsonl").write_text("".join(json.dumps({"kind": "cancelled", "source_name": c["name"], "source_url": c["url"]})
                                             + "\n" for c in cancels))
    try:
        import write_judged
        interests = write_judged.interest_ids()
    except Exception as e:  # no database keys (a dry run on a Mac): the judge then uses null
        interests, _ = [], failed.append(f"interest ids unread: {e}")
    checked = saved.get("listed", 0)  # set-aside pages left out
    summary = {"today": str(today), "run": check, "since": mark.isoformat() if mark else None,
               "fetched": checked, "changed": len(posts), "first_seen": 0, "to_read": len(posts),
               "batches": len(list((out / "batches").iterdir())), "failed": failed, "readers": [],
               "interests": interests, "apify_usd": round(cost, 3), "apify_runs": runs,
               "read_until": until.isoformat() if until and runs else None, "pictures": pics,
               "aside": saved.get("aside", []), "missed": saved.get("missed"), "cancelled": len(cancels),
               "again": len({p["url"] for p in saved.get("again") or ()}), "tabs": saved.get("tabs", []), "hosts": saved.get("hosts", []),
               "stories": (check, "stories") in lists and {"read": sum(p["file"].startswith("stories-") for p in posts),
                                                            "usd": saved.get("stories")}}
    run.prepared(summary)
    say_prepared(summary, out)


def say_prepared(s, out):
    mark = s["since"] and datetime.fromisoformat(s["since"])
    since = f"since {mark.astimezone(LOCAL):%a %b %-d %-I:%M %p}" if mark else "of the last days"
    print(f"[social] {s['run']}: {s['apify_runs']} Apify runs {since}, {s['fetched']} pages, {s['changed']} new posts in "
          f"{s['batches']} batches ({out / 'batches'}), Apify ${s['apify_usd']:.2f}")
    if s.get("cancelled"):
        print(f"[social] {s['cancelled']} Facebook events cancelled by their hosts: save marks their Events cancelled")
    if s.get("again"):
        print(f"[social] {s['again']} upcoming Events linked to a Facebook event are read again on {REREAD_DAY.title()}")
    if s.get("stories"):  # watch-every-place 25: the judge's answer says what each story became
        st = s["stories"]
        print(f"[social] stories: {st['read']} read, Apify ${st['usd']:.2f}" if st["usd"] is not None
              else "[social] stories: no Apify run since the last check")
    print(pictures_line(s["pictures"]))
    for t in s.get("tabs") or ():
        print(f'[social] Events tab lists events: {t}: give it "events": true in the page list')
    for h in s.get("hosts") or ():
        print(f"[social] Hosts a found Event, not on the list: {h}: two agent checks, then the page list")
    for a in s["aside"]:
        print(f"[social] {a}")
    for f in s["failed"]:
        print(f"[social] FAILED {f}")


def finish(run):
    """After the write: mark this check's runs read, so the next check starts after them, and the next
    prepare a new check."""
    prep = run.summary()
    run.finished()
    print(pictures_line(prep.get("pictures")))
    if not prep.get("read_until"):
        return print(f"[social] {prep['run']}: no Apify runs to mark")
    try:
        mark_read(prep["run"], prep["read_until"])
        if prep.get("missed") is not None:  # with the mark, so no run is counted twice
            # ponytail: last save wins; a busy and a weekly check overlapping (hours apart by schedule) could
            # undo the other's comeback. Save only the pages this check changed if they ever overlap.
            save_missed(prep["missed"])
    except Exception as e:  # the next check then reads these runs again; the writer merges repeats
        return print(f"[social] FAILED marking {prep['run']} read ({e})")
    print(f"[social] {prep['run']}: {prep['apify_runs']} runs marked read, up to "
          f"{datetime.fromisoformat(prep['read_until']).astimezone(LOCAL):%a %b %-d %-I:%M %p}")


def missed_checks(now=None):
    """Social checks that should have finished by this morning and didn't, for the morning report (BP app loopholes 09;
    Jesse, 2026-11-05: the Oct 22 refusal went unnoticed). A check's mark is the last Apify run it read, and the next
    check reads what a refused one left, so only the day's last check of each list counts: the busy mark should be past
    last night's 7 PM run, the weekly mark past yesterday's 3 PM run."""
    now = (now or datetime.now(LOCAL)).astimezone(LOCAL)
    yesterday = (now - timedelta(days=1)).replace(minute=0, second=0, microsecond=0)
    due = [("busy", "last evening's check", yesterday.replace(hour=19)),
           ("weekly", "yesterday afternoon's check", yesterday.replace(hour=WEEKLY_AT))]
    why = blocked()
    out = [block_line(why)] if why else []
    try:
        for run, name, by in due:
            mark = last_read(run)
            if not mark or mark < by:
                read = f"read up to {mark.astimezone(LOCAL):%a %b %-d %-I:%M %p}" if mark else "never read"
                out.append(f"{name} didn't finish ({read})")
    except Exception:  # an account Apify turned off is said even when its marks can't be read
        if not out:
            raise
    return out


def spend_line(used, cap):
    line = f"Apify: ${used:.2f} of ${cap:.0f} this month"
    if used >= cap - 0.01:
        return line + ". The cap is reached: Apify has stopped every check until the cycle resets."
    if used >= cap * HEADS_UP:
        return line + ". Heads-up: past 3/4 of the cap."
    return line


def spend():
    try:
        d = limits()
    except urllib.error.HTTPError as e:  # 401: the environment's Apify network secret is missing or wrong
        return f"Apify: spend unknown, Apify refused the request (HTTP {e.code}): check the routine's network secret"
    end, why = d.get("monthlyUsageCycle", {}).get("endAt", "")[:10], blocked()
    return (spend_line(float(d["current"]["monthlyUsageUsd"]), float(d["limits"]["maxMonthlyUsageUsd"]))
            + (f" (resets after {end})" if end else "") + (f". {block_line(why)}." if why else ""))


def selftest():
    ok = 0
    def check(cond, what):
        nonlocal ok
        if not cond:
            sys.exit(f"selftest failed: {what}")
        ok += 1
    t = lambda d, h, m: datetime(2026, 10, d, h, m, tzinfo=LOCAL)
    real_last_read, real_blocked = globals()["last_read"], globals()["blocked"]
    def missed(busy, weekly, now, why=None):
        globals()["last_read"], globals()["blocked"] = {"busy": busy, "weekly": weekly}.get, lambda: why
        try:
            return missed_checks(now)
        finally:
            globals()["last_read"], globals()["blocked"] = real_last_read, real_blocked
    thu, fri = t(29, 6, 0), t(30, 6, 0)  # Oct 29, 2026 is a Thursday
    check(missed(t(28, 21, 1), t(28, 15, 1), thu) == [], "both lists' last runs read by morning: nothing to say")
    check(missed(t(28, 12, 1), t(28, 15, 1), thu) == ["last evening's check didn't finish (read up to Wed Oct 28 12:01 PM)"],
          "only the morning run read: last evening's last check didn't finish")
    check(missed(t(29, 21, 1), t(28, 15, 1), fri) == ["yesterday afternoon's check didn't finish (read up to Wed Oct 28 3:01 PM)"],
          "the weekly list is read every afternoon now: Thursday's day unread is said on Friday")
    check(missed(None, t(29, 15, 1), fri) == ["last evening's check didn't finish (never read)"], "no mark at all")
    check(missed(t(28, 21, 1), t(28, 15, 1), thu, "Too many outstanding invoices")
          == ["Apify refuses every run: Too many outstanding invoices. Facebook and Instagram are read again once that is "
              "settled in Apify's console (Billing)"],
          "an account Apify turned off is said first, with why, so the 8 AM email carries it (watch-every-place 36)")
    def unreadable(run):
        raise RuntimeError("HTTP Error 429")
    globals()["last_read"], globals()["blocked"] = unreadable, lambda: "Too many outstanding invoices"
    try:
        said = missed_checks(thu)
    finally:
        globals()["last_read"], globals()["blocked"] = real_last_read, real_blocked
    check(said == [block_line("Too many outstanding invoices")], "the account turned off is said even when its marks can't be read")
    class Empty:
        def __enter__(self): return self
        def __exit__(self, *a): return False
        def read(self): return b""
    real_open = urllib.request.urlopen
    urllib.request.urlopen = lambda req, timeout=None: Empty()
    try:
        check(_http("DELETE", "/actor-tasks/x") is None, "Apify's empty answer to a delete is None, not a crash (smooth-mornings 22)")
    finally:
        urllib.request.urlopen = real_open
    check(actor_input("facebook", ["u"], "2026-11-11T14:30:00")["onlyPostsNewerThan"] == "2026-11-11T14:30:00",
          "a task reads back to a time")
    check([s for s in SCHEDULES if s[2] == "busy"] == [("bp-busy-7pm", "0 19 * * *", "busy")]
          and [(n, c) for n, c, r in SCHEDULES if r == "weekly"] == [(f"bp-weekly-{d}", f"0 15 * * {i}") for i, d in enumerate(DAYS)]
          and DAYS[0] == "sun", "the busy list once a day at 7pm; the weekly list a day at a time at 3pm, cron's Sunday first")
    jt = {"entry_id": "joetown", "name": "JoeTown", "kind": "instagram", "url": "https://www.instagram.com/joetownmn", "busy": True}
    story = {"pk": "4029", "username": "joetownmn", "taken_at": 1794594505,
             "image_versions2": {"candidates": [{"url": "https://cdn/s.jpg", "width": 640, "height": 1136},
                                                {"url": "https://cdn/b.jpg", "width": 1080, "height": 1920}]},
             "story_feed_media": [{"media_code": "DfsHcrOmuxC"}],
             "reel_mentions": [{"user": {"username": "JoetownMN"}}, {"user": {"username": "stearnshistorymuseum"}}],
             "story_link_stickers": [{"story_link": {"url": "https://l.instagram.com/?u=https%3A%2F%2Fmuseum.org%2Fevent-1%3Ffbclid%3DPAZ&e=AU",
                                                     "display_url": "museum.org/event-1"}}]}
    got, _ = post_pages("stories", [story, dict(story, pk="5", image_versions2={})], {canon(jt["url"]): jt})
    check(len(got) == 1 and got[0]["file"] == "stories-4029" and got[0]["entry_id"] == "joetown"
          and got[0]["pictures"] == [{"url": "https://cdn/b.jpg", "about": ""}]
          and got[0]["url"] == "https://www.instagram.com/p/DfsHcrOmuxC/"
          and "JoeTown shared this in its Instagram story on Friday, November 13 at 12:28 PM" in got[0]["text"]
          and "It tags: @stearnshistorymuseum\n" in got[0]["text"] and "Its link: https://museum.org/event-1" in got[0]["text"]
          and "words" not in got[0],
          f"a story is a page with its biggest picture, the post it shares as its link, its tags less its own and its link unwrapped; "
          f"one with no picture is none: {got}")
    check(actor_input("stories", [jt["url"], "https://www.instagram.com/krewerestaurant/"], None)
          == {"usernames": ["joetownmn", "krewerestaurant"], "dataToScrape": "stories"},
          "a stories task reads accounts by their handle, their live stories only")
    memo = {"mediaPk": "4040", "sourceUsername": "joetownmn", "takenAt": "2026-11-28T17:34:55.000Z", "imageUrl": "https://cdn/m.jpg",
            "sharedPosts": [{"shortCode": "DgX1", "url": "https://www.instagram.com/p/DgX1/"}],
            "mentions": [{"username": "bloomingbudsmn"}, {"username": "joetownmn"}], "links": ["https://museum.org/e?fbclid=Z"]}
    got, _ = post_pages("stories", [memo], {canon(jt["url"]): jt})
    check(len(got) == 1 and got[0]["file"] == "stories-4040" and got[0]["pictures"] == [{"url": "https://cdn/m.jpg", "about": ""}]
          and got[0]["url"] == "https://www.instagram.com/p/DgX1/" and "on Saturday, November 28 at 11:34 AM" in got[0]["text"]
          and "It tags: @bloomingbudsmn\n" in got[0]["text"] and "Its link: https://museum.org/e" in got[0]["text"],
          f"a memo23 story reads as the old actor's did: its picture, shared post, tags less its own, link (sourcing-costs 02): {got}")
    ig = {"shortCode": "DgA", "caption": "hi", "displayUrl": "https://cdn/a.jpg", "images": [{"url": "https://cdn/b.jpg"}]}
    check([p["url"] for p in picture_urls("instagram", ig)] == ["https://cdn/a.jpg", "https://cdn/b.jpg"],
          "topapi's pictures come as {url}: each is read")
    quiet = tally([("2026-11-29T01:00:00Z", ["https://www.facebook.com/a", "https://www.facebook.com/b"],
                    [{"inputUrl": "https://www.facebook.com/a", "postId": "1", "text": "x"}], "busy run", True)], {}, date(2026, 11, 29))
    old = tally([("2026-11-29T01:00:00Z", ["https://www.facebook.com/a", "https://www.facebook.com/b"],
                  [{"inputUrl": "https://www.facebook.com/a", "postId": "1", "text": "x"}], "busy run")], {}, date(2026, 11, 29))
    check(quiet[0] == {} and old[0].get("https://www.facebook.com/b", {}).get("misses") == 1,
          f"with a cheaper actor a page with no row read fine; with the old one it missed: {quiet[0]} {old[0]}")
    calls = []
    fake = lambda m, path, body=None: calls.append((m, path)) or {"data": {"id": "new"}}
    saved_api = globals()["api"]
    globals()["api"] = fake
    try:
        moved = put_task({"t": {"id": "old", "actUsername": "apify", "actName": "facebook-posts-scraper"}}, "t",
                         "alfalfa~facebook-posts-scraper", {"input": {}})
        kept = put_task({"t": {"id": "old", "actUsername": "alfalfa", "actName": "facebook-posts-scraper"}}, "t",
                        "alfalfa~facebook-posts-scraper", {"input": {}})
    finally:
        globals()["api"] = saved_api
    check(moved == "new" and kept == "old" and calls == [("DELETE", "/actor-tasks/old"), ("POST", "/actor-tasks"), ("PUT", "/actor-tasks/old")],
          f"a task on another actor is made again; one on its own actor is updated: {calls}")
    base = {"since": None, "run": "busy", "apify_runs": 2, "fetched": 9, "changed": 3, "batches": 1, "apify_usd": 0.3,
            "pictures": {"read": 0, "posts": 0, "tokens": 0, "failed": []}, "aside": [], "failed": []}
    lines = []
    for st in ({"read": 2, "usd": 0.1018}, {"read": 0, "usd": None}, False):
        said = io.StringIO()
        with contextlib.redirect_stdout(said):
            say_prepared(dict(base, stories=st), Path("."))
        lines.append([ln for ln in said.getvalue().splitlines() if "stories" in ln])
    check(lines == [["[social] stories: 2 read, Apify $0.10"], ["[social] stories: no Apify run since the last check"], []],
          f"the busy line counts the stories read and their cost, says when none were read, and a weekly check says nothing: {lines}")
    said = io.StringIO()
    with contextlib.redirect_stdout(said):
        say_prepared(dict(base, hosts=["Jeanne B's Tours https://www.facebook.com/jeannebstoursandshoppe"]), Path("."))
    check("[social] Hosts a found Event, not on the list: Jeanne B's Tours https://www.facebook.com/jeannebstoursandshoppe"
          in said.getvalue(), f"a host the list lacks is named for the answer: {said.getvalue()}")
    check(task_name("weekly", "events", "mon") == "bp-weekly-mon-events" and task_name("busy", "facebook") == "bp-busy-facebook",
          "a task's name")
    wed = datetime(2026, 11, 4, 21, 30, tzinfo=LOCAL)  # a Wednesday evening
    check(next_read(wed, "thu") == datetime(2026, 11, 5, 15, tzinfo=LOCAL) and next_read(wed, "wed") == datetime(2026, 11, 11, 15, tzinfo=LOCAL)
          and next_read(wed, "sun") == datetime(2026, 11, 8, 15, tzinfo=LOCAL)
          and next_read(datetime(2026, 11, 5, 15, tzinfo=LOCAL), "thu") == datetime(2026, 11, 12, 15, tzinfo=LOCAL),
          "a day's next read: later this week, or next week once its 3pm has come")
    check(monthly_try(wed, "thu") and monthly_try(wed, "sat") and not monthly_try(wed, "wed") and not monthly_try(wed, "mon"),
          "a day's monthly try: its next read falls on the month's first seven days")
    page = {"url": "https://www.facebook.com/krewe"}
    check(day_of(dict(page, day="tue")) == "tue" and day_of(page) in DAYS and day_of(page) == day_of({"url": "https://www.facebook.com/Krewe/"}),
          "a page's day is its own, else one its address picks, the same every time")
    real_good = globals()["last_good"]
    try:
        globals()["last_good"] = lambda task: task.get("good")
        began, now = datetime(2026, 11, 5, 21, 3, tzinfo=timezone.utc), datetime(2026, 11, 11, 16, tzinfo=timezone.utc)
        reads = [since({"good": datetime(2026, 11, 10, 15, 0, tzinfo=timezone.utc)}, began, now), since({"good": None}, began, now),
                 since(None, began, now), since(None, None, now)]
    finally:
        globals()["last_good"] = real_good
    check(reads == ["2026-11-10T14:00:00", "2026-11-05T20:03:00", "2026-11-05T20:03:00", "2026-11-04T15:00:00"],
          f"a read reaches an hour before its task's last good read; one that never read, back to when the days began, else a week: {reads}")
    by_url = {"https://www.facebook.com/krewe": {"name": "Krewe", "entry_id": "krewe", "url": "https://www.facebook.com/krewe"}}
    rows = [{"inputUrl": "https://www.facebook.com/krewe/", "postId": "1", "url": "https://fb/p/1", "text": "Trivia tonight at 7!",
             "time": "2026-10-22T23:05:00.000Z"},
            {"inputUrl": "https://www.facebook.com/krewe", "error": "no_items"},
            {"inputUrl": "https://www.facebook.com/gone", "error": "not_available"},
            {"inputUrl": "https://www.facebook.com/krewe", "postId": "2", "text": ""}]
    got, hidden = post_pages("facebook", rows, by_url)
    check(len(got) == 1 and got[0]["file"] == "facebook-1" and got[0]["trust"] == "official", "one post becomes one page")
    check("Thursday, October 22 at 6:05 PM" in got[0]["text"] and "Krewe posted this on Facebook" in got[0]["text"], "the page says who posted it and when, in Chicago time")
    check(hidden == ["https://www.facebook.com/gone: not_available"], "a hidden page is reported, an empty one is not")
    tab = lambda e: {"error": e, "input": "https://www.facebook.com/krewe/upcoming_hosted_events"}
    _, hidden = post_pages("events", [tab("no_results"), tab("blocked")], {events_tab(u): p for u, p in by_url.items()})
    check(hidden == ["Krewe: blocked"], "an events tab listing none says nothing; another error names its page")
    town = TOWNS[TOWN]
    TOWNS[TOWN] = dict(town, facebook_events_search="St. Joseph, Minnesota")  # a town with a words search
    try:
        worded = search_pages()
    finally:
        TOWNS[TOWN] = town
    sp, ex = worded[0], worded[-1]
    found = lambda eid, loc, **kw: {"inputUrl": sp["url"], "id": eid, "url": f"https://fb/e/{eid}", "name": "Stone Road Live",
                                    "location": loc, "dateTimeSentence": "Saturday, November 7, 2026 at 8:30 PM CST",
                                    "organizators": [{"name": "Stone Road"}], **kw}
    rows = [found("la", {"name": "The La Playette", "latitude": 45.565, "longitude": -94.32}),
            found("church", {"name": "Church of Saint Joseph of Saint Joseph", "contextualName": "Saint Joseph, MN, United States",
                             "latitude": 31.95, "longitude": -94.3}),
            found("avon", {"name": "Avon Community Church", "contextualName": "Avon, MN", "latitude": 45.609, "longitude": -94.451}),
            found("old", {}, isPast=True), found("nobody", {}, organizators=[]), found("kid", {}, name="Serenity's First Birthday"),
            found("obbink", {"name": "Obbink Distilling"}, inputUrl=ex["url"])]
    got, _ = post_pages("search", rows, {canon(sp["url"]): sp, canon(ex["url"]): ex})
    check([p["file"] for p in got] == ["search-la", "search-church", "search-obbink"] and got[0]["name"] == "Stone Road"
          and "Hosted by Stone Road." in got[0]["text"] and "8:30 PM" in got[0]["text"]
          and got[2]["text"].startswith("Found by searching Facebook's events"),
          "a found event is named for its host, from the words search or the town's events page; one past, hostless, "
          "a family's own day, or pinned far from town with no town word is left out")
    # BP app watch-every-place 34: a page that hosts or co-hosts a found Event, and that the list lacks, is proposed.
    hosted = [found("hoopla", {"name": "Jeanne B's Tours"}, organizators=[
                  {"name": "Jeanne B's Tours", "url": "https://www.facebook.com/jeannebstoursandshoppe", "id": "1"}]),
              found("walk", {"name": "Downtown St. Joseph"}, organizators=[
                  {"name": "WR Home & Clothing Co.", "url": "https://www.facebook.com/wrhomecompany", "id": "100063658129392"},
                  {"name": "Visit Joetown", "url": "https://www.facebook.com/JoetownMNcvb/", "id": "100064"},
                  {"name": "Saint Joseph Fire Department", "url": "https://www.facebook.com/profile.php?id=271301023797058",
                   "id": "271301023797058"}]),
              found("sing", {"name": "Downtown St. Joseph"}, organizators=[
                  {"name": "The Big Sing", "url": "https://www.facebook.com/groups/767078956061328", "id": "767078956061328"}]),
              found("again", {"name": "Downtown St. Joseph"}, organizators=[
                  {"name": "WR Home & Clothing Co.", "url": "https://www.facebook.com/wrhomecompany", "id": "100063658129392"}]),
              found("past", {}, isPast=True, organizators=[{"name": "Old Host", "url": "https://www.facebook.com/oldhost"}]),
              found("kid2", {}, name="Ava's Baby Shower", organizators=[{"name": "A Mom", "url": "https://www.facebook.com/amom"}]),
              found("avon2", {"name": "Avon Community Church", "contextualName": "Avon, MN", "latitude": 45.609,
                              "longitude": -94.451}, organizators=[{"name": "Avon Church", "url": "https://www.facebook.com/avonch"}]),
              {"error": "no_results", "inputUrl": "https://www.facebook.com/x/upcoming_hosted_events"}]
    listed = [{"kind": "facebook", "url": "https://www.facebook.com/JoetownMNcvb"},
              {"kind": "facebook", "url": "https://www.facebook.com/271301023797058"}]
    check(unlisted_hosts(hosted, listed) == ["Jeanne B's Tours https://www.facebook.com/jeannebstoursandshoppe",
                                             "WR Home & Clothing Co. https://www.facebook.com/wrhomecompany"],
          "each host or co-host of a found Event the list lacks is proposed once, by its page or its number; one of a past "
          "Event, a family's own day or an Event far from town is not, nor a group (never read: no login)")
    # Review fix, 2026-11-20: a /people/ or /pages/ link is known by its number, not by "people".
    check(fb_key("https://www.facebook.com/people/Jo-Bakery/61550000000001/") == "61550000000001"
          and fb_key("https://www.facebook.com/pages/St-Joe-Deli/123456?ref=x") == "123456"
          and unlisted_hosts([found("ppl", {"name": "Downtown St. Joseph"}, organizators=[
              {"name": "Jo Bakery", "url": "https://www.facebook.com/people/Jo-Bakery/61550000000001/"}])],
              [{"kind": "facebook", "url": "https://www.facebook.com/people/Other-Shop/61550000000002/"}])
          == ["Jo Bakery https://www.facebook.com/people/Jo-Bakery/61550000000001"],
          "a /people/ or /pages/ page is told apart by its number")
    # BP app watch-every-place 24: an Event in the app linked to a Facebook event is read again on the search's days,
    # named for its own host; its words and cover ride along as fingerprints; a cancelled one goes to the writer.
    check([p["file"] for p in got] == ["search-la", "search-church", "search-obbink"] and all("listing" in p for p in got),
          "a found event carries its listing's fingerprint")
    sig = lambda n: f"https://scontent.fbcdn.net/v/t39/746878698_1448_n.jpg?_nc_sid={n}&oh=x{n}"
    check(listing({"description": "Make a  wreath.", "imageUrl": sig(1)}) == listing({"description": "Make a wreath.", "imageUrl": sig(2)})
          and listing({"description": "Make a wreath.", "imageUrl": sig(1)}).split(".")[0]
          != listing({"description": "Make two wreaths.", "imageUrl": sig(1)}).split(".")[0]
          and listing({"description": "Make a wreath."}).endswith(".") and listing({}) == ".",
          "a listing's fingerprint: its words however spaced, its cover by file name whatever the signature")
    asked = []
    class Mentions:
        def rest(self, method, path, body=None, prefer=None):
            asked.append(path)
            later = {"event_date": "2026-11-28", "start_time": "4 PM"}
            return [{"source_name": "Visit Joetown", "source_url": "https://www.facebook.com/events/1596047658468573/",
                     "club_events": {"source_name": "JoeTown", "place_entry_id": "joetown", **later}},
                    {"source_name": "JoeTown", "source_url": "https://www.facebook.com/events/1596047658468573/?ref=1",
                     "club_events": {"source_name": "JoeTown", "place_entry_id": "joetown", **later}},
                    {"source_name": "Sunny Mary Meadow", "source_url": "https://www.facebook.com/events/1107906461871802",
                     "club_events": {"source_name": "Sunny Mary Meadow", "place_entry_id": None,
                                     "event_date": "2026-11-21", "start_time": "7 PM"}},
                    {"source_name": "RLC", "source_url": "https://www.facebook.com/events/1382973853614119/",  # 9-2 craft fair
                     "club_events": {"source_name": "RLC", "place_entry_id": "rlc", "event_date": "2026-11-21",
                                     "start_time": "9 AM"}},
                    {"source_name": "Sal's", "source_url": "https://www.facebook.com/events/1595756672032370/",
                     "club_events": {"source_name": "Sal's", "place_entry_id": "sals", "event_date": "2026-11-21",
                                     "start_time": None}}]
    again = rereads(Mentions(), date(2026, 11, 20))
    check([(p["url"], p["name"], p["day"], p["starts"]) for p in again] == [
              ("https://www.facebook.com/events/1107906461871802/", "Sunny Mary Meadow", "sat", "2026-11-21T19:00"),
              ("https://www.facebook.com/events/1382973853614119/", "RLC", "sat", "2026-11-21T09:00"),
              ("https://www.facebook.com/events/1595756672032370/", "Sal's", "sat", "2026-11-21T24:00"),
              ("https://www.facebook.com/events/1596047658468573/", "JoeTown", "sat", "2026-11-28T16:00")]
          and again[3]["entry_id"] == "joetown" and all(p["reread"] and p["kind"] == "search" for p in again)
          and "club_events.event_date=gte.2026-11-20" in asked[0] and "club_events.cancelled_at=is.null" in asked[0],
          "each upcoming Event's Facebook event is read again on Saturday, named for the Event's own host, with its start")
    tabbed = {canon(p["url"]): p for p in again}
    reread = lambda **kw: {"inputUrl": "https://www.facebook.com/events/1107906461871802/", "id": "1107906461871802",
                           "url": "https://www.facebook.com/events/1107906461871802/", "name": "Winter Wreath Workshop",
                           "dateTimeSentence": "Saturday, December 5, 2026 at 10:00 AM CST", "description": "Wreaths.",
                           "organizators": [{"name": "Someone Else"}], "location": {"name": "Sunny Mary Meadow"}, **kw}
    got, _ = post_pages("search", [reread()], tabbed)
    check(len(got) == 1 and got[0]["file"] == "events-1107906461871802" and got[0]["name"] == "Sunny Mary Meadow"
          and got[0]["text"].startswith("Sunny Mary Meadow lists this event on its Facebook page.") and got[0]["listing"],
          "an Event read again is its host's listing, judged once beside a tab's read of it")
    check(got[0]["words"] == "When: Saturday, December 5, 2026 at 10:00 AM CST\n\nWreaths.",
          "a Facebook event read again keeps its When and About, the host's words for the time-slot step and the feed judge")
    got, _ = post_pages("search", [reread(dateTimeSentence="Wednesday, December 23, 2026 at 5:30 PM – 8:30 PM CST", description="")], tabbed)
    check(got[0]["words"] == "When: Wednesday, December 23, 2026 at 5:30 PM – 8:30 PM CST",
          "the end its host set is in its words, though its About is empty: the feed judge keeps it (BP app backlog 96)")
    explore = "https://www.facebook.com/events/explore/saint-joseph-minnesota/106428566061156"
    got, _ = post_pages("search", [reread(inputUrl=explore)], {**tabbed, canon(explore): {"name": "Town page", "url": explore}})
    check(len(got) == 1 and got[0]["file"] == "events-1107906461871802" and got[0]["name"] == "Sunny Mary Meadow",
          "an Event read again that the town's events page returns too is its host's listing, as if read on its own")
    check([("/explore/" in p["url"], p["day"]) for p in worded] == [(False, "mon"), (True, "mon"), (True, "sat")]
          and [("/explore/" in p["url"], p["day"]) for p in search_pages()] == [(True, "mon"), (True, "sat")],
          "a town's words search is read on Mondays, its events page on Mondays and Saturdays; St. Joseph has no words "
          "search (2026-11-17: 36 of its 43 events were past)")
    g, kept, asked = globals(), [], []
    fakes = {"api": lambda m, path, body=None: asked.append(path),
             "by_name": lambda path: {"bp-weekly-sat-search": {"id": "s"}, "bp-weekly-mon-search": {"id": "m"}},
             "days_began": lambda: None, "page_lists": lambda root, missed, now, again: kept.append(again) or {}}
    saved = {k: g[k] for k in fakes}
    try:
        g.update(fakes)
        sync_tasks(None, {}, datetime(2026, 11, 20, 19, 30, tzinfo=LOCAL), again)  # Friday's check: Saturday 3 PM's read
        sync_tasks(None, {}, datetime(2026, 11, 21, 15, 45, tzinfo=LOCAL), again)  # after it: next Saturday's
    finally:
        g.update(saved)
    check(kept == [[again[0], again[2], again[3]], [again[3]]] and asked == [],
          "the Saturday task reads again only Events that start after its 3 PM read, one with no time that day too "
          "(Nov 21: 8 of 43 read had started; watch-every-place 41), with no look at the last search (watch-every-place 26)")
    # watch-every-place 36: the store is found with a read, so an account Apify turned off keeps its marks; made once
    stores, posted = {"data": {"items": [{"name": STORE, "id": "s1"}, {"name": "other", "id": "o"}]}}, []
    def store_api(m, path, body=None):
        if m == "POST":
            return posted.append(path) or {"data": {"id": "new"}}
        return stores if path.startswith("/key-value-stores?") else None
    saved = g["api"]
    try:
        g["api"] = store_api
        found = _store_id()
        stores["data"]["items"] = []
        made = _store_id()
    finally:
        g["api"] = saved
    check(found == "s1" and made == "new" and posted == [f"/key-value-stores?name={STORE}"],
          "the marks' store is found by name with a read; it is made only when it isn't there")
    me = lambda on, why=None: {"data": {"effectivePlatformFeatures": {"ACTORS": {"isEnabled": on, "disabledReason": why}}}}
    saved = g["api"]
    try:
        g["api"] = lambda m, path, body=None: me(False, "Too many outstanding invoices")
        off = blocked()
        g["api"] = lambda m, path, body=None: me(True)
        on = blocked()
        g["api"] = lambda *a, **k: (_ for _ in ()).throw(RuntimeError("Apify down"))
        unknown = blocked()
    finally:
        g["api"] = saved
    check((off, on, unknown) == ("Too many outstanding invoices", None, None),
          "Apify turned the account off: why; on, or Apify can't say: nothing")
    got, _ = post_pages("search", [reread(isCanceled=True), reread(isPast=True, id="2")], tabbed)
    check(got == [{"file": "cancelled-1107906461871802", "cancelled": True, "name": "Sunny Mary Meadow",
                   "url": "https://www.facebook.com/events/1107906461871802/"}],
          "a cancelled one is a line for the writer, never the models; a past one is nothing")
    got, _ = post_pages("events", [dict(reread(isCanceled=True), inputUrl=events_tab(by_url[next(iter(by_url))]["url"]))],
                        {events_tab(u): p for u, p in by_url.items()})
    check(len(got) == 1 and got[0]["cancelled"], "a cancelled event on a place's own tab too (until now it was judged live)")
    check([p["file"] for p in one_page_each([{"file": "search-1"}, {"file": "events-1"}, {"file": "search-2"},
                                             {"file": "facebook-9"}, {"file": "facebook-9"}])]
          == ["events-1", "search-2", "facebook-9"],
          "one page each: a post read twice once, a Facebook event's search copy left to its host's read")
    ig = [{"inputUrl": "https://www.instagram.com/krewe", "id": "9", "caption": "Live music Saturday", "timestamp": "2026-10-22T20:00:00Z"}]
    got, _ = post_pages("instagram", ig, {"https://www.instagram.com/krewe": {"name": "Krewe", "entry_id": "krewe", "url": "u"}})
    check(len(got) == 1 and "on Instagram on Thursday, October 22 at 3:00 PM" in got[0]["text"], "an Instagram post reads the same way")
    check(got[0]["posted"] == "2026-10-22T20:00:00+00:00" and "posted" not in post_pages("instagram", [dict(ig[0], timestamp="soon")],
          {"https://www.instagram.com/krewe": {"name": "Krewe", "entry_id": "krewe", "url": "u"}})[0][0]
          and posted_at(1794594505) == "2026-11-13T18:28:25+00:00" and posted_at(None) is None and posted_at("2026-10-22") is None,
          "a post keeps its own time as ISO for its News (town-feed 70): a number of seconds read too, a stamp that can't be "
          "read or has no zone left out")
    nt = {"name": "The North Table", "entry_id": "north-table", "url": "https://www.instagram.com/thenorthtables"}
    mh = {"name": "Milk & Honey Ciders", "entry_id": "milk-and-honey-ciders", "url": "https://www.instagram.com/milkandhoneyciders"}
    jt = {"name": "Joetown", "entry_id": "joetown", "url": "https://www.instagram.com/joetown"}
    watched = {canon(p["url"]): p for p in (nt, mh, jt)}
    collab = {"id": "c1", "caption": "Cider brunch Sunday 10am", "ownerUsername": "thenorthtables",
              "coauthorProducers": [{"username": "milkandhoneyciders"}, {"username": "joetownsmash"}],
              "mentions": ["joetown"], "taggedUsers": [{"username": "joetown"}]}
    got = [post_pages("instagram", [dict(collab, inputUrl=p["url"])], watched)[0][0] for p in (nt, mh)]
    check(all(g["entry_id"] == "north-table" and g["collabs"] == ["milk-and-honey-ciders"] for g in got),
          "a collab post read from either author's page is its owner's, made with the other; a co-author we don't watch, "
          "a mention and a tag are no collab, and joetown is not joetownsmash")
    got = post_pages("instagram", [dict(collab, inputUrl=mh["url"], ownerUsername="somefan")], watched)[0][0]
    check(got["entry_id"] == "milk-and-honey-ciders" and "collabs" not in got,
          "an owner we don't watch leaves the post with the page it was read from, made with nobody else")
    check("words" not in got, "someone else's post on a watched page keeps no words of the place's own (town-feed 65)")
    got = post_pages("instagram", [dict(collab, inputUrl=mh["url"])], watched)[0][0]
    check(got["words"] == "Cider brunch Sunday 10am", "a watched page's own post keeps its caption as its words")
    got = post_pages("facebook", [{"inputUrl": "https://www.facebook.com/krewe", "postId": "7", "url": "https://fb/p/7",
                                   "text": "  PASTRIES\n-Morning bun\n" + "x" * WORDS_MAX}], by_url)[0][0]
    check(got["words"].startswith("PASTRIES\n-Morning bun") and len(got["words"]) == WORDS_MAX,
          "a Facebook post's words keep their lines, trimmed, cut at the column's limit")
    teaser = "Come out to the cocktail lounge tonight for plump, juicing brains 🧠"  # Obbink, 2026-10-25
    check(needs_pictures(teaser) and needs_pictures(""), "a short caption or none reads its pictures")
    check(needs_pictures("Our fall menu is here " * 8) and not needs_pictures("Trivia night is back " * 8 + "at 7 pm"),
          "a long caption reads its pictures only when it gives no time of day")
    check(all(not needs_pictures("Doors open early " * 10 + t) for t in ("7:30", "7pm", "7 p.m.", "noon")), "the times it knows")
    ob = {"name": "Obbink Distillery", "entry_id": "distillery-obbink", "url": "https://www.instagram.com/obbinkdistilling"}
    rows = [{"inputUrl": ob["url"], "id": "5", "caption": teaser, "timestamp": "2026-10-25T21:00:00Z", "type": "Sidecar",
             "displayUrl": "https://cdn/a.jpg?sig=1", "alt": "May be an image of text that says 'TRIVIA'",
             "images": ["https://cdn/a.jpg?sig=2", "https://cdn/b.jpg", "https://cdn/c.jpg", "https://cdn/d.jpg"]},
            {"inputUrl": ob["url"], "id": "6", "caption": "", "displayUrl": "https://cdn/e.jpg"},
            {"inputUrl": ob["url"], "id": "7", "caption": ""}]
    got, _ = post_pages("instagram", rows, {ob["url"]: ob})
    check([p["file"] for p in got] == ["instagram-5", "instagram-6"], "a captionless post with a picture is a page; one without is not")
    check([x["url"] for x in got[0]["pictures"]] == ["https://cdn/a.jpg?sig=1", "https://cdn/b.jpg", "https://cdn/c.jpg"]
          and got[0]["pictures"][0]["about"].startswith("May be"), "a carousel's first three pictures, each once, with Meta's words")
    fb = [{"inputUrl": "https://www.facebook.com/krewe", "postId": "8", "text": "Fun night!",
           "media": [{"thumbnail": "https://fb/t.jpg", "photo_image": {"uri": "https://fb/full.jpg"}, "ocrText": "May be an image of text"}]}]
    check(post_pages("facebook", fb, by_url)[0][0]["pictures"] == [{"url": "https://fb/full.jpg", "about": "May be an image of text"}],
          "a Facebook post's full-size picture")
    with tempfile.TemporaryDirectory() as tmp:
        from PIL import Image
        tmp = Path(tmp)
        Image.new("RGB", (2400, 3000), "white").save(tmp / "flyer.png")
        w, h = fetch_picture((tmp / "flyer.png").as_uri(), tmp / "out.jpg")
        check((w, h) == (1254, 1568) and Image.open(tmp / "out.jpg").format == "JPEG", "a picture is shrunk to a 1568 px JPEG")
        def fake(url, dest):
            if "c.jpg" in url:
                raise OSError("HTTP Error 403")
            dest.write_bytes(b"x")
            return 1080, 1350
        pics = add_pictures(got, tmp / "pictures", fake)
        check(f"Picture 1: {tmp / 'pictures' / 'instagram-5-1.jpg'}" in got[0]["text"] and "read every word" in got[0]["text"]
              and "Meta's own description of picture 1: May be" in got[0]["text"] and "Picture 3:" not in got[0]["text"]
              and "pictures" not in got[0], "the page names each picture for the cheap model, Meta's words beside it")
        check(pics["read"] == 3 and pics["posts"] == 2 and pics["tokens"] == 3 * 1944 and len(pics["failed"]) == 1,
              "three read on two posts, one that would not download reported")
    line = pictures_line(pics)
    check("3 read on 2 posts" in line and "5,832 picture tokens" in line and "$0.003 for the cheap model" in line
          and "$0.047 more if the judge" in line and "1 would not download" in line, f"the cost line: {line}")
    check(pictures_line({"read": 0, "failed": []}) == "[social] pictures: none read", "a check with no pictures says so")
    check(spend_line(8.4, 19) == "Apify: $8.40 of $19 this month", "the plain spend line")
    check("Heads-up" not in spend_line(29.99, 40), "just under 3/4 of a $40 cap: no heads-up")
    check(spend_line(30, 40) == "Apify: $30.00 of $40 this month. Heads-up: past 3/4 of the cap.", "at 3/4: the heads-up")
    check("Heads-up" in spend_line(39.5, 40), "above 3/4: the heads-up")
    check("cap is reached" in spend_line(40, 40) and "Heads-up" not in spend_line(40, 40), "at the cap: the cap line alone")
    no_pil = ("import sys; sys.modules['PIL'] = None; import social; social.limits = lambda: "
              "{'current': {'monthlyUsageUsd': 8.4}, 'limits': {'maxMonthlyUsageUsd': 25}}; social.blocked = lambda: None; "
              "print(social.spend()); social.blocked = lambda: 'Too many outstanding invoices'; print(social.spend())")
    r = subprocess.run([sys.executable, "-c", no_pil], cwd=Path(__file__).resolve().parent, capture_output=True, text=True)
    check(r.stdout.split("\n")[0] == "Apify: $8.40 of $25 this month", f"spend runs with Pillow blocked: {r.stdout}{r.stderr[-300:]}")
    check(r.stdout.split("\n")[1] == "Apify: $8.40 of $25 this month. Apify refuses every run: Too many outstanding invoices. "
                                     "Facebook and Instagram are read again once that is settled in Apify's console (Billing).",
          f"an account Apify turned off is on the spend line, which the routine's Ready step reads: {r.stdout}")
    for cond, what in in_parts():
        check(cond, what)
    for cond, what in set_aside_reads():
        check(cond, what)
    for cond, what in done_alone():
        check(cond, what)
    for cond, what in quiet_pages():
        check(cond, what)
    for cond, what in setup_alone():
        check(cond, what)
    print(f"social.py selftest: {ok} passed, 0 failed")


def done_alone():
    """done through a Run, with Apify's store faked: it marks the runs read and saves the set-aside pages, and the check
    is over. Run again it writes the same marks, so nothing moves."""
    import contextlib
    g, wrote = globals(), []
    saved = g["mark_read"], g["save_missed"]
    g["mark_read"], g["save_missed"] = (lambda run, at: wrote.append(("read", run, at))), (lambda m: wrote.append(("missed", m)))
    until, missed = "2026-10-28T23:33:00+00:00", {"https://www.facebook.com/x": {"misses": 1, "why": "nothing back"}}

    def done(**prep):
        """One `done`, with what its prepare found: what it printed."""
        run = Run(folder, date(2026, 10, 28), check="busy")
        run.prepared({"today": "2026-10-28", "run": "busy", "apify_runs": 2, "pictures": None, **prep})
        said = io.StringIO()
        with contextlib.redirect_stdout(said):
            finish(run)
        return said.getvalue(), run.summary().get("done")
    try:
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            told, over = done(read_until=until, missed=missed)
            first = list(wrote)
            done(read_until=until, missed=missed)
            twice = list(wrote)
            wrote.clear()
            none = done(read_until=None, missed=missed)
            none_wrote = list(wrote)

            def refused(run, at):
                raise OSError("HTTP Error 401")
            g["mark_read"] = refused
            failed = done(read_until=until, missed=missed)
            failed_wrote = list(wrote)
    finally:
        g["mark_read"], g["save_missed"] = saved
    return [
        (first == [("read", "busy", until), ("missed", missed)] and over is True and "2 runs marked read" in told,
         f"done alone marks the runs read and saves the set-aside pages, and the check is over: {first}"),
        (twice == first * 2, "done run again writes the same marks"),
        (none_wrote == [] and none[1] is True and "no Apify runs to mark" in none[0], "a check with no runs marks nothing"),
        (failed_wrote == [] and "[social] FAILED marking busy read (HTTP Error 401)" in failed[0] and failed[1] is True,
         "a store that refuses is one line, and the set-aside pages wait with the mark, so no run is counted twice"),
    ]


def set_aside_reads():
    """Six checks against a fake Apify, offline, each prepare and done as the routine runs them: Sal's,
    on the busy list, comes back not available three busy reads in a row, then its day's weekly read
    (Thursday) finds a post. Krewe and Bo (busy) post nothing new on the busy reads; Hall (weekly, on
    Thursdays) posts; JT is weekly on Mondays. Apify's schedules are played by hand:
    each run reads its task's pages as they were when it started (smooth-mornings 04)."""
    import contextlib, write_judged
    g = globals()
    sals, krewe, bo, hall, jt = (f"https://www.facebook.com/{n}" for n in ("salsbar", "krewe", "bodiddleys", "hallcomponents", "jt"))
    pages = [{"entry_id": "la", "name": "La Playette", "kind": "facebook", "url": "https://www.facebook.com/la", "busy": False,
              "hidden": True, "day": "thu"},
             {"entry_id": "sals", "name": "Sal's Bar and Grill", "kind": "facebook", "url": sals, "busy": True, "day": "thu"},
             {"entry_id": "krewe", "name": "Krewe", "kind": "facebook", "url": krewe, "busy": True, "day": "thu",
              "events": True},
             {"entry_id": "bo", "name": "Bo", "kind": "facebook", "url": bo, "busy": True, "day": "thu"},
             {"entry_id": "hall", "name": "Hall", "kind": "facebook", "url": hall, "busy": False, "day": "thu"},
             {"entry_id": "jt", "name": "JT", "kind": "facebook", "url": jt, "busy": False, "day": "mon", "events": True},
             {"entry_id": "ad", "name": "Ad", "kind": "facebook", "url": "https://www.facebook.com/ad", "busy": False,
              "day": "thu", "skip": "only ads"}]
    tasks, runs, store, data = {}, {}, {"read-busy": {"finished_at": "2026-10-26T00:00:00+00:00"},
                                        "read-weekly": {"finished_at": "2026-10-26T00:00:00+00:00"}}, {}

    def apify(method, path, body=None):
        bits = path.split("?")[0].split("/")
        if path.startswith("/actor-tasks?"):
            return {"data": {"items": [{"name": n, "id": n} for n in tasks]}}
        if path.endswith("/runs?desc=true&limit=30"):
            return {"data": {"items": runs.get(bits[2], [])[::-1]}}
        if path.endswith("&status=SUCCEEDED"):  # last_good
            return {"data": {"items": [r for r in runs.get(bits[2], []) if r["status"] == "SUCCEEDED"][-1:]}}
        if path.endswith("/input"):  # a task's own input (since, for a task that has not read yet)
            return tasks.get(bits[2])
        if bits[1] == "actor-tasks":
            tasks[body.get("name") or bits[2]] = json.loads(json.dumps(body["input"]))
            return {"data": {"id": body.get("name") or bits[2]}}
        if path.startswith("/key-value-stores?"):
            return {"data": {"id": "s", "items": [{"name": STORE, "id": "s"}]}}
        if bits[1] == "key-value-stores":
            return store.update({bits[-1]: body}) if method == "PUT" else store.get(bits[-1])
        return data[bits[2]][0]  # a run's INPUT

    def ran(task, at, posting=(), quiet=()):
        """Apify's schedule starts `task` with its pages as they are: a page posts if `posting`, says it
        posted nothing new if `quiet`, else Apify says it is not available."""
        rid = f"r{len(data)}"
        given = [u["url"] for u in tasks[task]["startUrls"]]
        rows = [{"inputUrl": u, "postId": f"{rid}-{u[-4:]}", "url": f"{u}/posts/{rid}", "text": "Trivia tonight at 7 pm",
                 "time": at} if u in posting else {"inputUrl": u, "error": "no_items" if u in quiet else "not_available"}
                for u in given]
        data[rid] = (tasks[task], rows)
        runs.setdefault(task, []).append({"id": rid, "status": "SUCCEEDED", "startedAt": at, "finishedAt": at,
                                          "defaultDatasetId": rid, "usageTotalUsd": 0.01,
                                          "actId": "KoJrdxJCTtpon81KY"})  # an actor that writes no_items rows

    def check(name, when):
        now = datetime.fromisoformat(when)
        said, run = io.StringIO(), Run(folder, now.astimezone(LOCAL).date(), check=name, minutes=None)
        with contextlib.redirect_stdout(said):
            prepare(run, now)
            finish(run)
        return said.getvalue().splitlines()
    fakes = {"api": apify, "items": lambda rid: data[rid][1], "load": lambda root: ([], [])}
    saved = {k: g[k] for k in (*fakes, "find_root")}, write_judged.interest_ids
    said, inputs = [], {}
    try:
        with tempfile.TemporaryDirectory() as tmp:
            folder, root = Path(tmp) / "morning", Path(tmp)
            (root / "sources" / "social").mkdir(parents=True)
            (root / "sources" / "social" / f"{TOWN}.json").write_text(json.dumps(pages))
            g.update(fakes, find_root=lambda *a: root)
            write_judged.interest_ids = lambda: ["dining"]
            sync_tasks(root, {}, datetime(2026, 10, 26, tzinfo=LOCAL))
            for i, (day, hour) in enumerate([(26, 23), (27, 2), (27, 23), (28, 2)]):  # 6 and 9 PM Chicago, Mon and Tue
                ran("bp-busy-facebook", f"2026-10-{day}T{hour:02d}:05:00+00:00", quiet=[krewe, bo])
                said.append(check("busy", f"2026-10-{day}T{hour:02d}:30:00+00:00"))
                inputs[i] = {t: [u["url"] for u in x.get("startUrls", [])] for t, x in tasks.items()}
            ran("bp-weekly-thu-facebook", "2026-10-29T20:05:00+00:00", [hall, sals])  # Thursday 3 PM
            said.append(check("weekly", "2026-10-29T20:45:00+00:00"))
            ran("bp-busy-facebook", "2026-10-29T23:05:00+00:00", [krewe], [bo])
            said.append(check("busy", "2026-10-29T23:30:00+00:00"))
            inputs["after"] = {t: [u["url"] for u in x.get("startUrls", [])] for t, x in tasks.items()}
            on_lists = sorted(t for t, given in inputs["after"].items() if sals in given)
            wk = lambda *when: [p for p in page_lists(root, {canon(hall): {"aside": "2026-10-22"}},
                                                      datetime(2026, 11, *when, tzinfo=LOCAL)).get(("weekly", "facebook"), [])
                                if p["entry_id"] == "hall"]
            monthly = [len(wk(4, 21, 30)), len(wk(5, 0, 5)), len(wk(5, 15, 45))]
            ev = lambda *when: sorted(p["entry_id"] for p in page_lists(root, {}, datetime(2026, 11, *when, tzinfo=LOCAL))[("weekly", "events")])
            flagged = json.loads(json.dumps(pages)) + [
                {"entry_id": "m", "name": "M", "kind": "facebook", "url": "https://www.facebook.com/m", "busy": False, "day": "thu", "monthly": True},
                {"entry_id": "mi", "name": "Mi", "kind": "instagram", "url": "https://www.instagram.com/mi", "busy": True, "mirror": True},
                {"entry_id": "mi", "name": "Mi", "kind": "facebook", "url": "https://www.facebook.com/mi", "busy": False, "day": "thu",
                 "mirror": True, "events": True}]
            (root / "sources" / "social" / f"{TOWN}.json").write_text(json.dumps(flagged))
            at = lambda d: {k: sorted(p["entry_id"] for p in v) for k, v in page_lists(root, {}, d).items()}
            flags = [at(datetime(2026, 11, 4, 21, 30, tzinfo=LOCAL)), at(datetime(2026, 11, 10, 21, 30, tzinfo=LOCAL)),
                     page_lists(root, {}, None)]
            (root / "sources" / "social" / f"{TOWN}.json").write_text(json.dumps(pages))
            events_lists = [ev(4, 21, 30), ev(10, 21, 30),
                            sorted(p["entry_id"] for p in page_lists(root, {}, datetime(2026, 12, 31, 21, 30, tzinfo=LOCAL))[("weekly", "events")])]
            twice = [{"entry_id": "x", "name": "X", "kind": "search", "busy": False, "reread": True,
                      "url": "https://www.facebook.com/events/1/", "day": REREAD_DAY}]
            searched = page_lists(root, {}, None, twice)[("weekly", "search")]
            search_days = sorted(day_of(p) for p in searched if p.get("reread"))
    finally:
        g.update(saved[0])
        write_judged.interest_ids = saved[1]
    named = [i for i, lines in enumerate(said) if any("salsbar" in ln or "Sal's" in ln for ln in lines)]
    sal_lines = [[ln for ln in lines if "salsbar" in ln or "Sal's" in ln] for lines in said]
    counts = [next(ln.split(", ")[1] for ln in lines if ln.startswith("[social] busy:")) for lines in said[:4]]
    weekly_count = next(ln.split(", ")[1] for ln in said[4] if ln.startswith("[social] weekly:"))
    twenty_four = [f"https://www.facebook.com/p{i}" for i in range(24)]
    blocked = tally([(f"2026-10-2{i}", twenty_four, [], f"facebook run {i}") for i in range(3)], {}, date(2026, 10, 28))
    return [
        (search_days == ["sat"], "an Event read again sits in the Saturday search task only (watch-every-place 41)"),
        (sals not in inputs[3]["bp-busy-facebook"] and sals in inputs[3]["bp-weekly-thu-facebook"]
         and sals in inputs[2]["bp-busy-facebook"] and on_lists == ["bp-busy-facebook"]
         and all(krewe in inputs[i]["bp-busy-facebook"] for i in inputs) and counts == ["3 pages"] * 3 + ["2 pages"],
         "a social page not available three reads in a row leaves its paid list at the next sync, for its "
         "day's weekly read, and goes back on its list when that read finds it; one with no new posts stays; "
         "the pages count leaves set-aside pages out"),
        (inputs["after"]["bp-weekly-thu-facebook"] == [hall] and inputs["after"]["bp-weekly-mon-facebook"] == [jt]
         and weekly_count == "3 pages" and inputs["after"]["bp-weekly-mon-events"] == [events_tab(jt)]
         and not any("facebook.com/ad" in u for given in inputs["after"].values() for u in given),
         "each weekly page is in its own day's task; Thursday's check counts Thursday's pages (Hall's and Sal's posts, "
         "Krewe's Events tab, the one marked on Thursday); JT's marked Events tab is on Monday's task; a page "
         "that only advertises is in none"),
        (named == [2, 4] and sal_lines[2] == [f"[social] Set aside: Sal's Bar and Grill's Facebook {sals}: not available 3 "
                                         "reads in a row; off its paid list, tried every Thursday"]
         and sal_lines[4] == [f"[social] Back: Sal's Bar and Grill's Facebook {sals}: read again, back on its list"],
         "a social page is named the check it is set aside and the check it is back, and no other"),
        (events_lists == [["jt", "krewe"], ["jt", "krewe"], ["bo", "hall", "jt", "krewe", "la", "sals"]]
         and sorted(u for t, given in inputs["after"].items() if t.endswith("-search") for u in given)
         == sorted(p["url"] for p in search_pages()),
         "the weekly Events tabs read the pages marked `events`, and every one when its day falls in a quarter's "
         "first week (January's: hidden La Playette's too, never the page that only advertises); the town's events "
         "searches have tasks of their own"),
        ("m" in flags[0][("weekly", "facebook")] and "m" not in flags[1][("weekly", "facebook")]
         and any(p["entry_id"] == "m" for p in flags[2][("weekly", "facebook")])
         and "mi" not in flags[0].get(("busy", "instagram"), []) and "mi" not in flags[0][("weekly", "facebook")]
         and "mi" in flags[1][("weekly", "events")],
         "a page marked monthly is read in its day's first week of a month only (every page when finding a row's page); "
         "a mirror page's posts are never read, its marked Events tab is"),
        (monthly == [1, 1, 0], "a weekly page set aside is tried with its day's read in a month's first week, "
                               "by the clock: a 7:30 PM check that starts past midnight still puts it on"),
        (tally([("t", [sals, krewe, bo], [{"inputUrl": krewe, "error": "no_items"}, {"inputUrl": bo, "error": "no_items"}],
                 "x")] * 3, {}, date(2026, 10, 28))[0] == {sals: {"misses": 3, "why": "nothing back", "aside": "2026-10-28"}},
         "a page Apify gives no row for three reads in a row is set aside too"),
        (blocked[0] == {} and blocked[3] == [f"facebook run {i}: 24 of 24 pages not read, not counted" for i in range(3)],
         "a run that reads few of its pages (Facebook blocking Apify, a cap) counts against none, in one line"),
    ]


def quiet_pages():
    """tally's quiet rule offline: a weekly page with no new post four reads in a row is read once a month until
    it posts; a busy page never is; a page set aside for misses that reads again comes back, counting from one."""
    qa, busy = "https://www.facebook.com/quiet", "https://www.facebook.com/busy"
    none = lambda u: {"inputUrl": u, "error": "no_items"}
    reads = [(f"2026-11-0{i}", [qa, busy], [none(qa), none(busy)], f"run {i}") for i in range(1, 6)]
    day = date(2026, 11, 4)
    three, four, five = (tally(reads[:n], {}, day, {qa}) for n in (3, 4, 5))
    posted = tally([("2026-11-09", [qa], [{"inputUrl": qa, "postId": "1", "text": "Open late tonight"}], "r")], four[0], day, {qa})
    missed = {qa: {"misses": 3, "why": "not_available", "aside": "2026-11-01"}}
    again = tally([("2026-11-09", [qa], [none(qa)], "r")], missed, day, {qa})
    lists = {("weekly", "facebook"): [{"url": qa, "name": "Quiet", "kind": "facebook", "busy": False, "day": "tue"}],
             ("busy", "facebook"): [{"url": busy, "name": "Busy", "kind": "facebook", "busy": True, "day": "fri"}]}
    lines = aside_lines({**four[0], busy: {"misses": 3, "why": "not_available", "aside": "2026-11-04"}}, [qa, busy], [], lists)
    return [
        (three[0] == {qa: {"quiet": 3}} and four[0] == {qa: {"quiet": 4, "why": "no new posts", "aside": "2026-11-04"}}
         and four[1] == [qa] and five[0][qa]["quiet"] == 5 and five[1] == [qa] and busy not in five[0],
         "a weekly page with nothing new four reads in a row is set aside once, and stays; a busy page never is"),
        (posted[0] == {} and posted[2] == [qa], "a quiet page's first new post brings it back"),
        (again[0] == {qa: {"quiet": 1}} and again[2] == [qa], "a page set aside for misses that reads again is back, quiet from one"),
        (lines == [f"Set aside: Quiet's Facebook {qa}: no new posts 4 weekly reads in a row; off its weekly list, read on the "
                   "first Tuesday of each month",
                   f"Set aside: Busy's Facebook {busy}: not available 3 reads in a row; off its paid list, tried every Friday"],
         f"the words for a quiet page and for a busy one: {lines}"),
    ]


def setup_alone():
    """setup against a fake Apify, offline, the day the weekly list's days begin: a task per day and kind, a schedule
    per day starting only that day's tasks, every read reaching back to the last weekly check; the Thursday read's
    schedule and its read task deleted, a task whose run no check has read kept, and nothing that isn't the watch's
    touched."""
    import contextlib
    g = globals()
    pages = [{"entry_id": "krewe", "name": "Krewe", "kind": "facebook", "url": "https://www.facebook.com/krewe", "busy": True, "day": "fri",
              "events": True},
             {"entry_id": "hall", "name": "Hall", "kind": "facebook", "url": "https://www.facebook.com/hall", "busy": False, "day": "tue"},
             {"entry_id": "hall", "name": "Hall", "kind": "instagram", "url": "https://www.instagram.com/hall", "busy": False, "day": "tue"},
             {"entry_id": "jt", "name": "JT", "kind": "facebook", "url": "https://www.facebook.com/jt", "busy": False, "day": "sat"},
             {"entry_id": "jt", "name": "JT", "kind": "instagram", "url": "https://www.instagram.com/jt", "busy": True, "day": "sat", "stories": True}]
    task = lambda n, ran=None: {"name": n, "id": n, "stats": {"lastRunStartedAt": ran}}
    tasks = {n: task(n, r) for n, r in [("bp-busy-facebook", "2026-11-11T15:30:00Z"), ("bp-weekly-facebook", "2026-11-05T21:00:00Z"),
                                        ("bp-weekly-search", "2026-11-06T15:00:00Z"), ("bp-dig-facebook", None), ("bp-monthly-places", None)]}
    inputs, schedules, deleted = {}, {n: {"name": n, "id": n} for n in ("bp-busy-930am", "bp-busy-7pm", "bp-weekly", "bp-monthly-places")}, []
    store = {"read-busy": {"finished_at": "2026-11-11T15:40:00+00:00"}, "read-weekly": {"finished_at": "2026-11-05T21:03:00+00:00"}}

    def apify(method, path, body=None):
        bits = path.split("?")[0].split("/")
        if method == "DELETE":
            deleted.append(path)
            return (tasks if bits[1] == "actor-tasks" else schedules).pop(bits[2])
        if path.startswith("/actor-tasks?"):
            return {"data": {"items": list(tasks.values())}}
        if path.startswith("/schedules?"):
            return {"data": {"items": list(schedules.values())}}
        if path.endswith("&status=SUCCEEDED"):
            ran = tasks[bits[2]]["stats"]["lastRunStartedAt"]
            return {"data": {"items": [{"startedAt": ran}] if ran else []}}
        if bits[1] == "actor-tasks":
            name = body.get("name") or bits[2]
            tasks.setdefault(name, task(name))
            inputs[name] = body["input"]
            return {"data": {"id": name}}
        if bits[1] == "schedules":
            schedules[body["name"]] = dict(body, id=body["name"])
            return {"data": {"id": body["name"]}}
        if path.startswith("/key-value-stores?"):
            return {"data": {"id": "s", "items": [{"name": STORE, "id": "s"}]}}
        return store.update({bits[-1]: body}) if method == "PUT" else store.get(bits[-1])
    saved = {k: g[k] for k in ("api", "find_root", "load", "read_missed", "search_pages", "rereads")}
    try:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "sources" / "social").mkdir(parents=True)
            (root / "sources" / "social" / f"{TOWN}.json").write_text(json.dumps(pages))
            g.update(api=apify, find_root=lambda *a: root, load=lambda root: ([], []), read_missed=dict, search_pages=list,
                     rereads=lambda db, today: [])
            with contextlib.redirect_stdout(io.StringIO()):
                # A fixed day, outside a quarter's first week: on the real clock this failed from Dec 26, 2026, 3 PM,
                # when Saturday's next read became Jan 2 and JT's Events tab joined Saturday's tasks.
                setup(datetime(2026, 11, 12, 18, tzinfo=timezone.utc))
    finally:
        g.update(saved)
    weekly = {n: [a["actorTaskId"] for a in s["actions"]] for n, s in schedules.items() if n.startswith("bp-weekly-")}
    return [
        (weekly == {"bp-weekly-tue": ["bp-weekly-tue-facebook", "bp-weekly-tue-instagram"], "bp-weekly-sat": ["bp-weekly-sat-facebook"],
                    "bp-weekly-fri": ["bp-weekly-fri-events"]}
         and "bp-busy-930am" not in schedules and "/schedules/bp-busy-930am" in deleted
         and schedules["bp-weekly-tue"]["cronExpression"] == "0 15 * * 2"
         and not any("input" in a for s in schedules.values() for a in s.get("actions", [])),
         f"a schedule per day starts only that day's tasks (Krewe's Events tab on its Friday), and none overrides how far back: {weekly}"),
        ([a["actorTaskId"] for a in schedules["bp-busy-7pm"]["actions"]] == ["bp-busy-facebook", "bp-busy-instagram", "bp-busy-stories"]
         and inputs["bp-busy-stories"] == {"usernames": ["jt"], "dataToScrape": "stories"},
         f"a page's stories are read once a day, by the 7pm busy run alone: {schedules['bp-busy-7pm']['actions']}"),
        (inputs["bp-weekly-tue-facebook"]["onlyPostsNewerThan"] == "2026-11-05T20:03:00"
         and inputs["bp-weekly-sat-facebook"]["onlyPostsNewerThan"] == "2026-11-05T20:03:00"
         and inputs["bp-busy-facebook"]["onlyPostsNewerThan"] == "2026-11-11T14:30:00"
         and store["days-began"] == {"at": "2026-11-05T21:03:00+00:00"},
         "each day's first read reaches back to the last weekly check; the busy list to its own last read"),
        (sorted(deleted) == ["/actor-tasks/bp-weekly-facebook", "/schedules/bp-busy-930am", "/schedules/bp-weekly"]
         and {"bp-weekly-search", "bp-dig-facebook", "bp-monthly-places"} <= set(tasks) and "bp-monthly-places" in schedules,
         f"the Thursday read's schedule and read task, and the 9:30am busy schedule, are deleted; one with a run no check has read is kept; the dig's "
         f"and the accounts' are never touched: {deleted}"),
    ]


def in_parts():
    """prepare in 2-minute parts against a fake Apify whose run is still going for 200 seconds and
    pictures that take 30 seconds each, offline on a fake clock; then one long check, and one whose
    run never ends."""
    import contextlib, run as runner, write_judged
    g, clock, got = globals(), type("Clock", (), {})(), []
    day, at = date(2026, 10, 28), datetime(2026, 10, 28, 23, 30, tzinfo=timezone.utc)
    clock.monotonic = clock.time = lambda: clock.t
    clock.sleep = lambda s: setattr(clock, "t", clock.t + s)
    page = {"url": "https://www.facebook.com/krewe", "name": "Krewe", "entry_id": "krewe", "category": None}
    rows = [{"inputUrl": page["url"], "postId": str(i), "url": f"https://fb/p/{i}", "text": "Fun night!",
             "time": "2026-10-28T22:00:00.000Z", "media": [{"photo_image": {"uri": f"https://fb/{i}.jpg"}}]} for i in range(3)]

    def apify(method, path, body=None):
        if path.startswith("/actor-tasks?"):
            return {"data": {"items": [{"name": "bp-busy-facebook", "id": "t1"}]}}
        done = clock.t >= 1000 + ends
        return {"data": {"items": [{"id": "r1", "status": "SUCCEEDED" if done else "RUNNING", "startedAt": "2026-10-28T23:25:00Z",
                                    "finishedAt": "2026-10-28T23:33:00Z" if done else None, "defaultDatasetId": "d1",
                                    "usageTotalUsd": 0.17}]}}

    def picture(url, dest):
        got.append(url)
        clock.t += 30
        dest.write_bytes(b"x")
        return 1080, 1350

    def check(minutes):
        """One check's prepare, part after part: each part's words, and the batches it laid out."""
        clock.t, said = 1000.0, []
        if (folder / "prepare.json").exists():  # the last check's `done`: this prepare starts a new check
            Run(folder, day).finished()
        while len(said) < 6 and (not said or "run again" in said[-1]):
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                prepare(Run(folder, day, check="busy", minutes=minutes), at)
            said.append(out.getvalue())
        return said, {f.name: f.read_text() for f in (folder / "batches").iterdir()} if (folder / "batches").exists() else {}
    fakes = {"api": apify, "items": lambda d: rows, "sync_tasks": lambda root, *a: None, "fetch_picture": picture,
             "rereads": lambda db, today: [], "blocked": lambda: None,
             "read_missed": dict,
             "last_read": lambda run: datetime(2026, 10, 28, 2, 40, tzinfo=timezone.utc), "time": clock,
             "page_lists": lambda root, *a: {("busy", "facebook"): [page]}}
    saved = {k: g[k] for k in (*fakes, "find_root")}, runner.time, write_judged.interest_ids
    try:
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "morning"
            g.update(fakes, find_root=lambda *a: Path(tmp))
            runner.time, write_judged.interest_ids = clock, lambda: ["dining"]
            ends = 200
            one, one_batches = check(None)
            got.clear()
            parts, batches = check(2)
            pictures = list(got)
            ends = float("inf")
            never, _ = check(2)
            again, flags = io.StringIO(), folder / "flags.jsonl"
            flags.write_text("{}\n")  # the helpers' flags, already in
            with contextlib.redirect_stdout(again):  # run again once done, before `done`: nothing read again
                prepare(Run(folder, day, check="busy", minutes=2), at)
            again = (again.getvalue(), flags.exists())
            off, g["blocked"] = io.StringIO(), lambda: "Too many outstanding invoices"
            with contextlib.redirect_stdout(off):  # an account Apify turned off: why, and nothing read
                prepare(Run(Path(tmp) / "off", day, check="busy", minutes=2), at)
            off = (off.getvalue(), sorted(p.name for p in (Path(tmp) / "off").glob("**/*")))
    finally:
        g.update(saved[0])
        runner.time, write_judged.interest_ids = saved[1:]
    (n, parts), (m, never) = (len(parts), parts + [""] * 3), (len(never), never + [""] * 4)  # a failing check reads as one
    return [
        (parts[0] == "[social] run again: bp-busy-facebook still running on Apify\n" and n == 3,
         "a run still going when the part's time is spent: run again, not a wait past it"),
        (parts[1] == "[social] run again: 1 posts' pictures still to read\n"
         and sorted(pictures) == [f"https://fb/{i}.jpg" for i in range(3)],
         "pictures over parts: each read once, the rest left for the next part"),
        (batches == one_batches and len(batches) == 1 and parts[2].split("\n")[0] == one[0].split("\n")[0],
         "the parts lay out what one long check does"),
        (m == 4 and "[social] FAILED bp-busy-facebook still running after 8 minutes" in never[3],
         "a run that never ends is waited for 8 minutes over every part, then left for the next check"),
        (again[0].startswith("[social] prepared already") and again[0].endswith(never[3]) and again[1],
         "prepare run again once done says its summary again and starts nothing over"),
        (off[0] == "[social] FAILED Apify refuses every run: Too many outstanding invoices. Facebook and Instagram are "
                   "read again once that is settled in Apify's console (Billing)\n[social] nothing read or marked: answer "
                   "with the line above and stop\n" and not any(n in ("social-part.json", "prepare.json") for n in off[1]),
         f"an account Apify turned off: prepare says why and reads nothing, so no old run is judged again: {off}"),
    ]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("step", nargs="?", choices=["setup", "prepare", "done", "spend"])
    ap.add_argument("run", nargs="?", choices=["busy", "weekly"])
    ap.add_argument("--today", help="YYYY-MM-DD; default today in Chicago")
    ap.add_argument("--town", default=DEFAULT, help="the town whose page list (sources/social/<town>.json) is read")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    global TOWN
    lookup(args.town)
    TOWN = args.town
    if args.step == "spend":
        return print(spend())
    if args.step == "setup":
        return setup()
    now = datetime.now(timezone.utc)
    today = date.fromisoformat(args.today) if args.today else now.astimezone(LOCAL).date()
    run = Run(find_root() / ".runs" / "morning", today, check=args.run)
    if args.step == "done":
        return finish(run)
    if args.step != "prepare" or not args.run:
        ap.error("setup, prepare busy|weekly, done, or spend")
    prepare(run, now)


if __name__ == "__main__":
    main()
