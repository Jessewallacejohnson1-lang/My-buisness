#!/usr/bin/env python3
"""
signups.py: an Event you can't sign up for any more leaves the Town feed (BP app watch-every-place 49; Jesse,
2026-10-17: "if your not able ot signup or go dont recommend it").

The writer keeps an Event out only as it is first listed, and a calendar's feed never says "Registration is filled": the
Event's own page does. `keep`, a step of `morning.py finish`, reads the own page of every found Event showing in the Town feed, each
page once, through the registry's polite fetch, never a paid read. A page that says its sign-ups are full, closed or
sold out, or that they closed on a day now past, marks its Events closed (club_events.signups_closed_by = 'page'), and
a page read well that no longer says so opens the ones it closed. The Town feed leaves a closed Event out, except for
someone Going to it or who Hearted it. The writer marks the ones its own items say (write_judged.mark_signups:
'listing', and 'catalog' for the City's catalog); a page never opens those.

An own page is one Event's (or one series'): its link is no page the registry watches, no site's front page, no link
two titles share, and not a social page, a game's, or a calendar built by script (SKIP). Never a guess: a line with an
"if", "until" or "early", one about another thing (a waitlist, a tour, parking), or a page that doesn't name the Event
says nothing.

The same read looks for a series' missed nights (BP app watch-every-place 63): an own page with two Events or more (on
Ticket Tailor, its select-date page too) whose dates include one the app holds no Event for gives a `Missing date` line
under the report's own heading. Report only; nothing is written.

`gone`, its own step of `morning.py finish`, asks for the pages of one date each that Church Center gives (DATE_PAGE):
a church that takes one date off its calendar, as in a holiday week, takes that page down (BP app backlog 152). An
Event of the next SOON days whose every such page answers 404 or 410, twice, is called off (cancelled_at), as one its
schedule dropped is, so it leaves the Town feed. More than half of a site's pages gone is the site changing: nothing written.

  python3 sources/scripts/signups.py look           every own page read, what it would do; nothing written
  python3 sources/scripts/signups.py --selftest
"""

import argparse, json, re, sys, urllib.error, urllib.parse
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402
from event_parts import MONTHS, SOCIAL, days_in, polite, raw_page  # noqa: E402
from write_judged import same_host, words  # noqa: E402

# Pages built by script, or a game's: nothing about sign-ups in what the polite fetch reads.
SKIP = re.compile(r"(gobound\.com|mshsl\.org|churchcenter\.com)/|/public/events/|/api/", re.I)
DATE_PAGE = re.compile(r"https?://[\w.-]+\.churchcenter\.com/calendar/event/\d+", re.I)
SOON = timedelta(days=7)  # a date comes off its calendar only days ahead
LINE = 160  # a longer line is prose, not a notice
WHAT = r"(?:online\s+)?(?:pre-?)?(?:registrations?|sign[- ]?ups?|enroll?ment|ticket sales)"
# The notice ends at its state word, a waitlist aside: "This program is filled with music" is none.
CLOSED = re.compile(
    rf"(?:\b{WHAT}(?:\s+for this \w+)?\s*(?:(?:is|are|has|have)\s+(?:now\s+|been\s+|already\s+)*(?:filled|full|closed|ended|over|no longer (?:open|available))"
    r"|[:–-]\s*(?:filled|full|closed))"
    r"|\b(?:this|the) (?:event|class|workshop|retreat|session|program|course|dinner|trip|camp)\s+(?:is|has)\s+(?:now\s+|been\s+|already\s+)*(?:full|filled|sold out)"
    r"|^\W*(?:now\s+)?sold[- ]?out)\s*(?:[.!;,)–-].*|\band\b.*\bwait.*|$)", re.I)
# "Registration closes Tuesday, November 24": a month and day, never "closes when full".
DEADLINE = re.compile(rf"\b{WHAT}\s+(?:closes?|closed|ends?|ended|deadline(?:\s+is|:)?)\s*(?:on|is|:)?\s*"
                      r"(?:(?:sun|mon|tues|wednes|thurs|fri|satur)day,?\s+)?"
                      r"(" + "|".join(MONTHS) + r")[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(20\d\d))?\b", re.I)
# Words that make a line no plain notice about the Event's own sign-ups.
UNSURE = re.compile(r"\b(if|when|once|until|unless|before|after|early|late|bird|discount|price|rate|guaranteed?|t-?shirts?|last year|"
                    r"previous|parking|hotel|vendors?|volunteers?|sponsors?|booths?|lodging|overnight|childcare|vip)\b", re.I)
# Nobody is turned away: whoever comes can still go.
WALK_IN = re.compile(r"\b(walk-?ins?|drop-?ins?|at the door)\b|\b(day[- ]of|race[- ]day|same[- ]day|on-?site) "
                     r"(registration|sign[- ]?ups?|tickets?|entr(y|ies))\b", re.I)
# A button someone can still press, so a notice on the page may be another date's, tier's or Event's.
OPEN = re.compile(r"\W*(register( now| here| online| today)?|sign up( now| here| online)?|add to cart|(buy|get) tickets?( now)?)\W*", re.I)
OTHERS = re.compile(r"\W*(related|upcoming|more|other|similar) (events?|programs?|classes|retreats)\b|you (may|might) also (like|enjoy)", re.I)


def says(text, title, day, today):
    """The line of an Event's own page saying nobody can sign up any more; "" when it names the Event and says no such
    thing; None when it doesn't name the Event (a script-built page, another page), or says it beside a sign-up someone can
    still press (another date's, another ticket's): that says nothing either way."""
    lines = [" ".join(ln.split()) for ln in (text or "").splitlines()]
    lines = lines[:next((i for i, ln in enumerate(lines) if OTHERS.match(ln)), None)]  # its own part of the page
    want = words(title)
    if not want or sum(bool(want & words(ln)) for ln in lines) == 0 \
            or len(want & set().union(*(words(ln) for ln in lines))) < min(2, len(want)):
        return None
    if any(WALK_IN.search(ln) for ln in lines):
        return ""
    live = any(OPEN.fullmatch(ln) for ln in lines)
    for ln in lines:
        if not ln or len(ln) > LINE or UNSURE.search(ln):
            continue
        if CLOSED.search(ln):
            return None if live else ln
        d = DEADLINE.search(ln)
        if d:
            year = int(d[3]) if d[3] else day.year
            try:
                last = date(year, MONTHS.index(d[1].lower()[:3]) + 1, int(d[2]))
                if not d[3] and last > day:  # "closes December 28" for an Event in January
                    last = last.replace(year=year - 1)
            except ValueError:
                continue
            if last < today:
                return None if live else ln
    return ""


# A ticket site whose Event page says "Multiple dates" and lists them on another page (watch-every-place 63).
# ponytail: one site's rule; add a site here when a series' dates are on another of its pages.
DATES_PAGE = ((re.compile(r"^https?://(?:www\.)?buytickets\.at/([^/?#]+)/(\d+)", re.I),
               r"https://www.tickettailor.com/events/\1/\2/select-date"),)
# A line whose date is a deadline or a notice, never a night of the series.
NOT_A_NIGHT = re.compile(r"\b(deadlines?|due|closes?|closed|until|refunds?|refundable|before|register by|order by|posted|updated)\b", re.I)
LATER = timedelta(days=60)  # a date this far past the series' last night is another season's


def dates_page(url):
    """The page a ticket site lists an Event's dates on, when that isn't its own page; else None."""
    return next((rx.sub(to, url, count=1) for rx, to in DATES_PAGE if rx.match(url)), None)


def missing_dates(text, have, today):
    """The days the page lists from today to LATER past the series' last night that have no Event: `have` is every
    day the app holds for the page, in any state."""
    last, out = max(have) + LATER, set()
    for ln in (text or "").splitlines():
        if NOT_A_NIGHT.search(ln):
            continue
        for month, d in days_in(ln):
            for year in (today.year, today.year + 1):  # the next one to come
                try:
                    day = date(year, month, d)
                except ValueError:
                    continue
                if day >= today:
                    break
            else:
                continue
            if day <= last:
                out.add(day)
    return sorted(out - set(have))


def missing_lines(db, url, events, text, today, read):
    """A series' page (two Events or more): each date it lists that the app has no Event for (watch-every-place 63).
    Report only: nothing writes a missed night yet (Jesse, 2026-11-30). A night counts as held when the same host has an
    Event of the series' name that day, whatever its link: the Trobec's Dec 22 is under its ticket page's other address,
    and the monastery's Lenten Sacred Pause of Mar 3 under that night's own (watch-every-place 91)."""
    if len(events) < 2 or not text:
        return []
    lines = text.splitlines()
    text = "\n".join(lines[:next((i for i, ln in enumerate(lines) if OTHERS.match(" ".join(ln.split()))), None)])  # not "Related Events"
    if more := dates_page(url):
        try:
            text += "\n" + (read(more) or "")
        except Exception as e:  # the own page's dates still count
            print(f"[missing dates] {more}: {' '.join(str(e).split())[:120]}")
    named = lambda vs: urllib.parse.quote(",".join('"' + v.replace('"', "") + '"' for v in sorted(vs)), safe=',"')
    who = ",".join(f"{k}.in.({named(vs)})" for k in ("source_url", "source_name", "place_entry_id")
                   if (vs := {r[k] for r in events if r.get(k)}))
    held = db.rest("GET", f"club_events?select=event_date,source_url,title,source_name,place_entry_id&or=({who})"
                          f"&event_date=gte.{today}") or []  # any state: a hidden or not-yet-showing night is no missed one
    name = min((r["title"] for r in events), key=len)
    days = lambda rows: {date.fromisoformat(str(r["event_date"])[:10]) for r in rows}
    elsewhere = days(r for r in held if words(name) <= words(r["title"]) and any(same_host(r, e) for e in events))
    return [f"- Missing date: {name}, {d:%a %b} {d.day}, on its page, not in the app" for d in
            missing_dates(text, days(r for r in held + events if r.get("source_url") == url), today) if d not in elsewhere]


def one_name(rows):
    """One Event or one series: each title's words all inside the longest's ("Lenten Sacred Pause" and its "• In Person")."""
    said = [words(r["title"]) for r in rows]
    return all(w and w <= max(said, key=len) for w in said)


def own_pages(rows, watched=()):
    """{link: its Events}, for the links that are one Event's own page."""
    by = {}
    for r in rows:
        by.setdefault((r.get("source_url") or "").strip(), []).append(r)
    bare = {w.rstrip("/") for w in watched}
    return {u: rs for u, rs in by.items()
            if u.startswith("http") and not SOCIAL.search(u) and not SKIP.search(u) and u.rstrip("/") not in bare
            and (urllib.parse.urlsplit(u).path.strip("/") or urllib.parse.urlsplit(u).query)
            and one_name(rs)}


def candidates(db, today):
    """Every upcoming found Event in the Town feed (its show-from day is here), or closed by its page; games aside. One
    not showing yet is read the morning it starts to: the City's pages are 20 seconds apart."""
    return db.rest("GET", "club_events?select=id,title,event_date,source_url,source_name,place_entry_id,signups_closed_by"
                          "&status=eq.approved&kind=eq.event&cancelled_at=is.null&sport=is.null&club_id=is.null"
                          f"&submitted_by=is.null&event_date=gte.{today}&or=(shows_from.lte.{today},signups_closed_by.eq.page)"
                          "&order=event_date,id&limit=1000") or []


def line(word, rows, why, url):
    days = ", ".join(f"{date.fromisoformat(str(r['event_date'])[:10]):%b} {int(str(r['event_date'])[8:10])}" for r in rows)
    return f"- {word}: {rows[0]['title']}, {days}" + (f': "{why}"' if why else "") + f" ({url})"


def keep(run_, dry_run=False, read=polite):
    """Anything that breaks is one line, never a lost report."""
    try:
        return kept_lines(run_, dry_run, read)
    except Exception as e:
        return [f"[morning] sign-ups failed: {' '.join(str(e).split())[:200]}"]


def kept_lines(run_, dry_run, read):
    """The report's lines. Each page is read and its Events marked in one go, kept as it goes, so a finish run again
    reads only the pages left."""
    part = run_.part(f"signups{'-dry-run' if dry_run else ''}.json", {"done": [], "lines": [], "failed": 0})
    if part.saved.get("over"):
        return part.saved["lines"]
    db, today = run_.db, run_.today
    rows = candidates(db, today)
    watched = [s["url"] for s in db.rest("GET", "sources?select=url&status=eq.active") or []]
    pages = own_pages(rows, watched)
    for url, events in pages.items():
        if url in part.saved["done"]:
            continue
        if run.late(run_.stop):
            part.save()
            return [f"[morning] run again: {len(part.saved['done'])} of {len(pages)} sign-up pages read"]
        try:
            text = read(url)
        except Exception as e:  # a page that can't be read says nothing, and the rest are still read
            part.saved["failed"] += 1
            print(f"[sign-ups] {url}: {' '.join(str(e).split())[:120]}")
            text = None
        shut, opened, why = [], [], ""
        for r in events if text else ():
            said = says(text, r["title"], date.fromisoformat(str(r["event_date"])[:10]), today)
            if said and not r.get("signups_closed_by"):
                shut.append(r)
                why = said
            elif said == "" and r.get("signups_closed_by") == "page":
                opened.append(r)
        for rs, to in ((shut, "page"), (opened, None)):
            if rs and not dry_run:
                was = "is.null" if to else "eq.page"
                db.rest("PATCH", f"club_events?id=in.({','.join(r['id'] for r in rs)})&signups_closed_by={was}",
                        {"signups_closed_by": to}, prefer="return=minimal")
        part.saved["lines"] += ([line("Sign-ups closed, out of the Town feed", shut, why, url)] if shut else []) \
            + ([line("Sign-ups open again, back in the Town feed", opened, "", url)] if opened else [])
        part.saved.setdefault("missing", []).extend(missing_lines(db, url, events, text, today, read))
        part.saved["done"].append(url)
        part.save()
    # A page closed them, and no page of their own is left to read (the registry watches it now): open, not shut for good.
    read_here = {r["id"] for rs in pages.values() for r in rs}
    if lost := [r for r in rows if r.get("signups_closed_by") == "page" and r["id"] not in read_here]:
        if not dry_run:
            db.rest("PATCH", f"club_events?id=in.({','.join(r['id'] for r in lost)})&signups_closed_by=eq.page",
                    {"signups_closed_by": None}, prefer="return=minimal")
        part.saved["lines"] += [line("Its page is no longer its own, back in the Town feed", [r], "", r["source_url"]) for r in lost]
    failed = part.saved["failed"]
    part.saved["lines"].insert(0, f"- Sign-up pages: {len(pages) - failed} of {len(pages)} read")
    if part.saved.get("missing"):
        part.saved["lines"] += ["Missing dates:"] + part.saved["missing"]
    part.saved["over"] = True
    part.save()
    return part.saved["lines"]


def is_gone(url, read):
    """True: the page is taken down (404 or 410). False: it is there. None: anything else says nothing."""
    try:
        read(url)
        return False
    except urllib.error.HTTPError as e:
        return True if e.code in (404, 410) else None
    except Exception:
        return None


def gone(run_, dry_run=False, read=raw_page):
    """The report's lines: each Event called off because its host took its page down. Anything that breaks is one line."""
    try:
        return gone_lines(run_, dry_run, read)
    except Exception as e:
        return [f"[morning] dates taken down failed: {' '.join(str(e).split())[:200]}"]


def gone_lines(run_, dry_run, read):
    part = run_.part(f"gone-dates{'-dry-run' if dry_run else ''}.json", {"asked": {}, "lines": None})
    if part.saved["lines"] is not None:
        return part.saved["lines"]
    rows = run_.db.rest("GET", "club_events?select=id,title,event_date,source_url,event_mentions(source_url)"
                               "&status=eq.approved&kind=eq.event&cancelled_at=is.null&club_id=is.null&submitted_by=is.null"
                               f"&event_date=gte.{run_.today}&event_date=lte.{run_.today + SOON}&order=event_date,id&limit=1000") or []
    # An Event the host listed again under a new page has that page in its Mentions, so one page still up keeps it.
    own = lambda r: sorted({m[0] for u in (r.get("source_url"), *(x.get("source_url") for x in r.get("event_mentions") or ()))
                            if (m := DATE_PAGE.match(u or ""))})
    pages, asked = {r["id"]: own(r) for r in rows}, part.saved["asked"]
    for url in sorted({u for us in pages.values() for u in us} - set(asked)):
        if run.late(run_.stop):
            part.save()
            return [f"[morning] run again: {len(asked)} pages of one date asked"]
        asked[url] = is_gone(url, read)
    site = lambda u: urllib.parse.urlsplit(u).netloc.lower()
    changed = {s for s in map(site, asked) if 2 * sum(asked[u] is True for u in asked if site(u) == s) > sum(site(u) == s for u in asked)}
    off = [r for r in rows if pages[r["id"]] and all(asked[u] and site(u) not in changed for u in pages[r["id"]])
           and all(is_gone(u, read) for u in pages[r["id"]])]
    if off and not dry_run:
        run_.db.rest("PATCH", f"club_events?id=in.({','.join(r['id'] for r in off)})&cancelled_at=is.null",
                     {"cancelled_at": datetime.now(timezone.utc).isoformat()}, prefer="return=minimal")
    part.saved["lines"] = [line("Its host took it off its calendar, out of the Town feed", [r], "", pages[r["id"]][0]) for r in off] \
        + [f"- {s}: more than half of its pages are gone, so the site changed; nothing called off" for s in sorted(changed)]
    part.save()
    return part.saved["lines"]


def selftest():
    import tempfile
    from morning_run import Run, FakeDb
    ok = lambda cond, why: checks.append((bool(cond), why))
    checks, today, dec4 = [], date(2026, 11, 23), date(2026, 12, 4)
    said = lambda *lines, title="Advent Sacred Pause", day=dec4, now=today: says("\n".join((title, *lines)), title, day, now)
    ok(said("Registration is filled.") == "Registration is filled.", "the monastery's page: full")
    for ln in ("Registration is now closed", "Registration: Closed", "Sign-ups are full", "Sold Out", "SOLD OUT!", "This class is full.",
               "Registration has ended.", "Online registration is closed.", "Sign-ups are full; join the waitlist",
               "Registration is full and there is a waitlist"):
        ok(said(ln), f"closed: {ln}")
    for ln in ("Registration is open.", "Registration closes when full.", "Registration will close once the class is full",
               "Until registration is full", "Early bird registration is closed", "Vendor registration is closed",
               "Register early, last year this event sold out fast", "Registration Fee Quantity *", "The museum is closed Mondays",
               "We fully respect if you want to refuse cookies", "Full moon hike", "Parking registration is closed", "This program is filled with music",
               "This event is full of family fun", "Registration Full Day: $45", "Registration over the phone: 320-555-0100",
               "Registration deadline Nov 20 to guarantee a T-shirt", "VIP: sold out"):
        ok(said(ln) == "", f"says nothing: {ln}")
    ok(said("Registration closes Tuesday, November 24.") == "", "its last day is still open")
    ok(said("Registration closes Tuesday, November 24.", now=date(2026, 11, 24)) == "", "open on the day itself")
    ok(said("Registration closes Tuesday, November 24.", now=date(2026, 11, 25)), "closed the day after")
    ok(said("Registration closes December 28", day=date(2027, 1, 8), now=date(2026, 12, 29)), "a January Event's December day")
    ok(said("Registration closes December 28", day=date(2027, 1, 8)) == "", "and not a year early")
    ok(said("Registration closes Nov 20", "Race day registration opens at 8") == "", "walk-ins still go")
    ok(said("Online ticket sales have ended.", "Tickets at the door $10.") == "", "tickets at the door")
    ok(said("Registration is closed.", "A day of prayer") == "Registration is closed.", "a day of prayer is no day-of sign-up")
    ok(said("December 2", "Registration is filled.", "December 9", "Register here") is None, "another date is still open")
    ok(said("Sold out", "General admission", "Add to cart") is None, "another ticket is still on sale")
    ok(said("Come along", "Related Events", "Sold Out") == "", "another Event's notice")
    ok(said("Registration is filled.", "Registration closes Tuesday, December 1.") == "Registration is filled.", "full wins over a day to come")
    ok(says("Menu\nRegistration is closed", "Advent Sacred Pause", dec4, today) is None, "a page that doesn't name the Event says nothing")
    ok(says("", "Advent Sacred Pause", dec4, today) is None, "an empty page says nothing")

    ev = lambda i, title, url, closed=None, day="2026-12-04": {"id": i, "title": title, "event_date": day, "source_url": url,
                                                              "source_name": "H", "signups_closed_by": closed}
    rows = [ev("a", "Advent Sacred Pause", "https://h/event/pause/", day="2026-12-02"),
            ev("b", "Advent Sacred Pause • Online", "https://h/event/pause/"),
            ev("c", "Praying With Icons", "https://h/event/icons/", "page"),
            ev("d", "Paint and Sip", "https://h/event/paint/", "catalog"),
            ev("e", "Bingo", "https://h/events/"), ev("f", "Trivia", "https://h/events/"),
            ev("g", "Gala", "https://h.org/"), ev("h", "Dance", "https://www.facebook.com/events/1/"),
            ev("i", "Game", "https://www.gobound.com/direct/x"), ev("j", "Concert", "https://h/calendar"),
            ev("k", "Broken Page Night", "https://h/event/broken/", "page"), ev("l", "Winter Retreat", "https://h/event/shell/", "page"),
            ev("m", "Concert", "https://h/calendar", "page")]
    ok(set(own_pages(rows, ["https://h/calendar/"])) == {f"https://h/event/{p}/" for p in ("pause", "icons", "paint", "broken", "shell")},
       "own pages: not a list two titles share, a front page, a social page, a game's or a watched page")
    text = {"https://h/event/pause/": "Advent Sacred Pause\nRegistration is filled.", "https://h/event/icons/": "Praying With Icons\nRegister here",
            "https://h/event/paint/": "Paint and Sip\nRegister", "https://h/event/shell/": "Please enable JavaScript"}
    reads = []

    def read(url):
        reads.append(url)
        return text[url]  # KeyError: the broken page
    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={"club_events?select": rows, "sources?": [{"url": "https://h/calendar/"}]})
        r = Run(Path(tmp), today, db)
        dry = keep(r, True, read)
        ok(not db.writes() and len(dry) == 4, "a dry run reads and writes nothing")
        lines = keep(r, False, read)
        ok([(c[1], c[2]) for c in db.writes()] ==
           [("club_events?id=in.(a,b)&signups_closed_by=is.null", {"signups_closed_by": "page"}),
            ("club_events?id=in.(c)&signups_closed_by=eq.page", {"signups_closed_by": None}),
            ("club_events?id=in.(m)&signups_closed_by=eq.page", {"signups_closed_by": None})],
           "a full page closes its Events; a page open again opens only what a page closed; one that can't be read changes nothing")
        ok(lines == ["- Sign-up pages: 4 of 5 read",
                     '- Sign-ups closed, out of the Town feed: Advent Sacred Pause, Dec 2, Dec 4: "Registration is filled." (https://h/event/pause/)',
                     "- Sign-ups open again, back in the Town feed: Praying With Icons, Dec 4 (https://h/event/icons/)",
                     "- Its page is no longer its own, back in the Town feed: Concert, Dec 4 (https://h/calendar)"], "the report names each")
        n = len(db.calls), len(reads)
        ok(keep(r, False, read) == lines and (len(db.calls), len(reads)) == n, "a finish run again reads and writes nothing more")
        late = Run(Path(tmp) / "late", today, db, minutes=1)
        late.folder.mkdir()
        late.stop = 0.0
        ok(keep(late, False, read)[0].startswith("[morning] run again"), "a part out of time carries on in the next")
        refused = FakeDb(answers={"club_events?select": lambda *a: 1 / 0})
        ok(keep(Run(Path(tmp) / "x", today, refused))[0].startswith("[morning] sign-ups failed"), "a step that breaks is a line")

    # watch-every-place 63: the Trobec's Express ticket page as the polite fetch read it on 2026-11-30, cut short.
    own = "https://buytickets.at/trobecsbusservice/2542539"
    trobec = {own: "Trobec's Express - Holiday Lights Tour\nMultiple dates and times\nBuy tickets\n"
                   "💙 Sensory-Friendly Night: Tuesday, December 22\nTickets are refundable up to 7 days before your tour date.",
              "https://www.tickettailor.com/events/trobecsbusservice/2542539/select-date":
                  "Select occurrence\n" + "".join(f"{d} , 2026 6:00 PM - 8:30 PM\nClear date selection\n{d} , 2026\n" for d in
                                                  ("Sun Dec 13", "Thu Dec 17", "Tue Dec 22", "Wed Dec 23", "Sat Dec 26"))}
    nights = lambda *days: [ev(f"t{d}", "The Trobec’s Express", own, day=f"2026-12-{d}") for d in days]
    lines = lambda events, held=(), text=trobec: missing_lines(FakeDb(answers={"club_events?select": list(held)}), own, events,
                                                               text[own], today, text.__getitem__)
    ok(lines(nights(13, 17, 22, 23)) == ["- Missing date: The Trobec’s Express, Sat Dec 26, on its page, not in the app"],
       "the Trobec's page without the Dec 26 night names it")
    ok(lines(nights(13, 17, 22, 23, 26)) == [], "and with it, nothing")
    ok(lines(nights(13, 17, 22, 23), held=nights(26)) == [], "a night the app holds but doesn't show yet is no missed one")
    ok(lines(nights(13)) == [], "one Event is no series")
    # watch-every-place 91: a night saved under the page's other link, the Trobec's Dec 22 and the monastery's Mar 3.
    sister = "https://www.tickettailor.com/events/trobecsbusservice/2542539"
    under = [ev("s22", "Trobec's Express: Sensory-Friendly Night", sister, day="2026-12-22"),
             ev("s23", "Trobec's Express Christmas Lights", sister, day="2026-12-23")]
    ok(lines(nights(13, 17, 26), held=under) == [], "a night the app holds under the page's other link is no missed one")
    ok(lines(nights(13, 17, 26), held=[dict(under[0], source_name="Another host"), dict(under[1], title="Bus garage tour")])
       == [f"- Missing date: The Trobec’s Express, {d}, on its page, not in the app" for d in ("Tue Dec 22", "Wed Dec 23")],
       "but another host's Event that day, or the host's under another name, holds nothing")
    pause = "https://sbm.osb.org/event/lenten-sacred-pause-virtual/2027-%s/"
    lent = lambda link, *days: [ev(f"l{d}", "Lenten Sacred Pause", pause % link, day=f"2027-{d}") for d in days]
    ok(missing_lines(FakeDb(answers={"club_events?select": lent("02-24", "02-24") + lent("03-03", "03-03")}), pause % "02-17",
                     lent("02-17", "03-10", "03-17", "03-24"), "Lenten Sacred Pause • Virtual\n"
                     "Dates:  Wednesdays, February 17, 24, March 3, 10, 17, 24", date(2027, 2, 24), None) == [],
       "nor is one whose night has a link of its own")
    quarry = "https://h/free-holiday-movies/"
    movies = [ev(f"q{d}", "Free Holiday Movies at Quarry Cinema", quarry, day=d) for d in
              ("2026-11-27", "2026-12-05", "2026-12-12", "2026-12-19", "2026-12-26")]
    ok(missing_lines(FakeDb(), quarry, movies, "Free Holiday Movies\nNov 27, Dec 5, Dec 12, Dec 19 and Dec 26 at 10 AM\n"
                     "Posted Nov 2\nTickets free; reserve by Dec 1 · RSVP closes Dec 24\nRelated Events\nAdvent Retreat\nDecember 4",
                     today, None) == [],
       "a series whose dates are all in the app, and a page's other dates, name nothing")
    ok(missing_dates("Jan 9 and Jan 16, 2027\nAlso Mar 30", {date(2026, 12, 12)}, today) == [date(2027, 1, 9), date(2027, 1, 16)],
       "a date after New Year is next year's; one months past the last night is another season's")
    with tempfile.TemporaryDirectory() as tmp:
        db = FakeDb(answers={"club_events?select=event_date": [], "club_events?select": nights(13, 17, 22, 23), "sources?": []})
        got = keep(Run(Path(tmp), today, db), True, trobec.__getitem__)
        ok(got[-2:] == ["Missing dates:", "- Missing date: The Trobec’s Express, Sat Dec 26, on its page, not in the app"],
           "the morning report shows them under their own heading")
    # BP app backlog 152: New Year's week 2026-27, the church's own pages as they answered on 2026-12-31.
    page = "https://church-of-st-joseph-470993.churchcenter.com/calendar/event/"
    lists = "https://church-of-st-joseph-470993.churchcenter.com/calendar?view=list"
    week = [dict(id=i, title=t, event_date=d, source_url=u, event_mentions=[{"source_url": m} for m in ms]) for i, t, d, u, ms in (
        ("hands", "Willing Hands", "2027-01-06", page + "175908460", [page + "175908460"]),
        ("social", "Friday Social", "2027-01-01", lists, [lists, page + "189227434"]),
        ("mass", "Mass", "2026-12-31", page + "1", [page + "1"]), ("ador", "Adoration", "2026-12-31", page + "2", []),
        ("again", "Choir", "2027-01-05", page + "3", [page + "3", page + "4"]), ("down", "Fitness", "2027-01-05", page + "5", []),
        ("blip", "Bible Study", "2027-01-05", page + "6", []), ("list", "OCIA", "2027-01-05", lists, [lists]))]
    http = lambda code: urllib.error.HTTPError("u", code, "x", {}, None)
    answers = {"175908460": [404, 404], "189227434": [404, 410], "1": [200], "2": [200], "3": [404], "4": [200], "5": [503], "6": [404, 200]}

    def site_(left):
        def ask(url):
            code = left[url.removeprefix(page)].pop(0)
            if code != 200:
                raise http(code)
            return "a page"
        return ask
    fresh = lambda: site_({k: list(v) for k, v in answers.items()})
    with tempfile.TemporaryDirectory() as tmp:
        db, day = FakeDb(answers={"club_events?select": week}), date(2026, 12, 31)
        ok(len(gone(Run(Path(tmp), day, db), True, fresh())) == 2 and not db.writes(), "a dry run calls nothing off")
        got = gone(Run(Path(tmp), day, db), False, fresh())
        ok([c[1] for c in db.writes()] == ["club_events?id=in.(hands,social)&cancelled_at=is.null"] and set(db.writes()[0][2]) == {"cancelled_at"},
           "called off: gone twice; not one still up, listed again on a new page, unreadable, back the second time, or on the list only")
        ok(got == [f"- Its host took it off its calendar, out of the Town feed: Willing Hands, Jan 6 ({page}175908460)",
                   f"- Its host took it off its calendar, out of the Town feed: Friday Social, Jan 1 ({page}189227434)"], "the report names each")
        ok(gone(Run(Path(tmp), day, db), False, None) == got and len(db.writes()) == 1, "a finish run again asks and writes nothing more")
        moved = FakeDb(answers={"club_events?select": week})
        (Path(tmp) / "moved").mkdir()
        got = gone(Run(Path(tmp) / "moved", day, moved), False, site_({k: [404, 404] for k in answers}))
        ok(not moved.writes() and "the site changed" in got[0], "a site whose pages are all gone calls nothing off")
        ok(gone(Run(Path(tmp) / "x", day, FakeDb(answers={"club_events?select": lambda *a: 1 / 0})))[0].startswith("[morning] dates taken down failed"),
           "a step that breaks is a line")
    failed = [why for good, why in checks if not good]
    for why in failed:
        print(f"FAIL {why}")
    print(f"{len(checks) - len(failed)} passed, {len(failed)} failed")
    return not failed


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("step", nargs="?", choices=["look"])
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        sys.exit(0 if selftest() else 1)
    if a.step == "look":
        import tempfile
        from morning_run import Run
        from read_events import LOCAL
        with tempfile.TemporaryDirectory() as tmp:
            now = Run(Path(tmp), datetime.now(LOCAL).date(), run.Supabase(), minutes=None)
            print("\n".join(gone(now, True) + keep(now, True)))
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
