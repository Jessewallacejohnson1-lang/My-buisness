#!/usr/bin/env python3
"""
writer_wins.py: which writer wins on each fact of a listed Event (BP app codebase-health-3 04).

Once an Event is listed, several writers can change it: the next re-read of its source (write_judged.plan), the describe
helper (morning.describe), the tag helper (morning.tag), the audience helper (audience.keep) and the feed judge
(public.feed_judge). TABLE says, for each fact, who may change it over whom and what decides. Each writer sends its facts
through change(row, writer, facts), which answers the columns to send, or None; public.apply_judged writes what the plan
sends as given and holds no rule of its own (supabase/migrations/*_writer_wins.sql).

The feed judge writes in the database, and each fix it makes is stamped: feed_judgments.was keeps the value it replaced,
and listed_for_writer hands them over as `judge_was`. A re-read that still says what the judge replaced keeps the fix; a
source that changed that fact since wins again.

  python3 sources/scripts/writer_wins.py --selftest
  python3 sources/scripts/writer_wins.py fields     FIELDS, an Event's limits, as JSON
"""

import json, re, sys
from datetime import datetime
from pathlib import Path

TABLE = {
    "host": "Who puts it on (write_judged.who_hosts; BP app right-host, Jesse, 2027-01-01): the name its listing's own words or "
            "its calendar's label give, else who listed it first; two schools that both list it are both its hosts. Then only the name "
            "changes: link and id stay the listing's. An Event first listed by a paper takes its host's name, link and id once the "
            "host's own calendar lists it (host_listing; Jesse, 2026-12-30). Before it is live, the name both event_check helpers "
            "give. A host set by hand stands.",
    "title": "The source's re-read, but a long one (over TITLE_MAX) keeps a short one already listed: the morning or "
             "Jesse shortened it. Not a game's, which names both teams however long (event-of-the-day 04). The judge's fix stands while the source says what it replaced.",
    "time": "The source's re-read (start, all day, end). The plan never hands a time-less Mention over (Jesse, "
            "2026-11-06). The judge's fix stands while the source says what it replaced.",
    "date": "The source's re-read; a show open for days (`run:` id) keeps its first day (town-feed 62). The judge's "
            "fix stands while the source says what it replaced.",
    "place": "The source's re-read; one that names no place keeps it (school-search 09), and so does a fall back to its "
             "poster's own place (write_judged.back_home). The judge's fix stands while the source says what it replaced.",
    "About": "The host's own words changed (source_words' first half): the newest, whoever wrote the last (Jesse, "
             "2026-11-14). Else a game whose place changed takes its schedule's (watch-every-place 50). Else a source "
             "fills one nobody wrote (about_written_at) when longer, or when it gives a time the old one lacks. The "
             "describe helper writes one nobody wrote; it and the judge stamp about_written_at.",
    "price": "A source's when it gives one, but a social post never over its own page's (data-audit 01); describe's "
             "over a source's. The judge's fix stands while the source says what it replaced.",
    "sign-up date": "A source's when it gives one, else the one listed (watch-every-place 51).",
    "who it's for": "Age and gender: a source's when it says one, and describe's age; the audience helper's word only "
                    "where no age is (audience_at). The judge's age fix stands while the source says what it replaced. A "
                    "school visit is the audience helpers' alone, and turns followers only off for good (town-feed 109).",
    "status": "write_judged.plan decides: a new Event waits (pending) until event_check.py puts it live; a decline for a "
              "misread goes back to pending when the source changes its title, date, time or place; an admin's call stands.",
    "show-from day": "Kept unless the date moved; a show's never (event-lead-time).",
    "category": "The first one stands; the tag helper fills an empty one.",
}

# An Event's facts, each once (codebase-health-3 12): its shape, its limit and the briefs that write it. The writer
# (write_judged), the describe and tag steps (morning), the audience step and the readers' title tidy (read_events) read
# their limits here; t_briefs_name_their_limits holds each brief to them, and supabase/tests/event_fields.test.mjs the
# database's constraints. A new field, or a new limit: one edit here, then the briefs and the constraint it names.
SKILL = "title-and-place/SKILL.md"  # in .claude/skills; the rest are in sources/models
FIELDS = {
    # A card's two lines, and the Town's Event of the day poster in two.
    "title": {"shape": "text", "max": 40, "briefs": ("judge.md", "morning.md", "feed-judge.md", SKILL)},
    # What the morning's model shortens a News title to; whether one fits is write_judged.headline_fits.
    "news title": {"shape": "text", "max": 30, "briefs": ("judge.md", "morning.md", "feed-judge.md", SKILL)},
    "news line": {"shape": "text", "max": 75, "briefs": ("judge.md", "feed-judge.md")},  # a News card's second line
    # A deal or sale's second line, each item with its price; the card folds it at two lines (BP app news-card-deals).
    "deal line": {"shape": "text", "max": 160, "briefs": ("judge.md", "feed-judge.md")},
    # The About our helpers write: one look (BP app short-abouts; Jesse, 2027-01-01: "these descriptions are a little too long").
    "our about": {"shape": "text", "max": 200, "briefs": ("judge.md", "describe.md", "feed-judge.md")},
    "description": {"shape": "text", "max": 1000, "briefs": ()},  # the About's column: a host's own pasted words, a neighbour's
    # The Event page's price line wraps (watch-every-place 53, Jesse: "prices up to 100 letters").
    "price": {"shape": "text", "max": 100, "briefs": ("judge.md", "describe.md", "feed-judge.md")},
    # What it is, beside its name: one to three words (club_events_what_short).
    "what": {"shape": "words", "max": 24, "most_words": 3, "briefs": ("tag.md",)},
    # Who it's for, by age or word (club_events_ages_shape): write_judged.ages_of makes the shapes, audience.py the words.
    "ages": {"shape": "one of", "words": ("Older adults", "Families", "Kids", "Teens", "Adults"),
             "shapes": ("21+", "Ages 6–14", "Ages 12 and under"), "briefs": ("audience.md",)},
    "for_gender": {"shape": "one of", "words": ("female", "male"), "briefs": ()},  # club_events_for_gender
}
TITLE_MAX = FIELDS["title"]["max"]
MODELS = Path(__file__).resolve().parent.parent / "models"
LIMIT = re.compile(r"\b(\d[\d,]*) characters (?:at most|or fewer)|\bat most (\d[\d,]*) characters", re.I)


def brief_path(name):
    return MODELS.parent.parent / ".claude" / "skills" / name if "/" in name else MODELS / name


def brief_faults(texts=None):
    """What a brief says against FIELDS: a limit it names that no field it writes has, a field's limit it doesn't name,
    a word it doesn't give. `texts`: {brief: text} in place of the files."""
    texts = texts or {}
    briefs = sorted({b for f in FIELDS.values() for b in f["briefs"]} | set(texts))
    out = []
    for b in briefs:
        text = texts.get(b) or brief_path(b).read_text()
        fields = {k: f for k, f in FIELDS.items() if b in f["briefs"]}
        named = {int((m[1] or m[2]).replace(",", "")) for m in LIMIT.finditer(text)}
        limits = {f["max"] for f in fields.values() if f["shape"] != "one of"}
        out += [f"{b}: names {n} characters, no field it writes has that limit" for n in sorted(named - limits)]
        out += [f"{b}: {k}'s {f['max']:,} characters are not named" for k, f in fields.items()
                if f["shape"] != "one of" and f["max"] not in named]
        out += [f"{b}: {k}'s word {w!r} is not named" for k, f in fields.items() if f["shape"] == "one of"
                for w in f["words"] if f"`{w}`" not in text]
    return out




TIMED = re.compile(r"\d\s*(a\.?m\b|p\.?m\b)|\bnoon\b", re.I)  # an About that gives a time (watch-every-place 50)
SOCIAL_LINK = re.compile(r"(facebook|instagram)\.com/", re.I)  # a social post's link; write_judged reads it from here
# The mark each Event the plan sends carries: public.apply_judged refuses an Event without it, so a morning script from
# before this table (it sent a listed Event whole, for the database to judge) can't write over a row (codebase-health-3 04).
PLAN = 2


def norm(v):
    """A value as compared: empty is empty whatever its shape, and a time with its offset is one instant."""
    if v in (None, "", []):
        return None
    if isinstance(v, str) and re.match(r"\d{4}-\d\d-\d\dT", v):
        try:
            return datetime.fromisoformat(v.replace("Z", "+00:00"))
        except ValueError:
            return v
    return v


def same(a, b):
    """A column a listing doesn't carry counts as empty: nothing known there, nothing to clear."""
    return norm(a) == norm(b)


def half(words, i):
    """One half of source_words ("words.cover"), "" when it has none."""
    parts = (words or "").split(".")
    return parts[i] if len(parts) > i else ""


def by_source(row, f):
    """A re-read of a listed Event (`f`, the plan's row for it) over the row listed: every fact the plan writes."""
    judge = row.get("judge_was") or {}
    kept = lambda k: k in judge and same(f.get(k), judge[k])  # the source still says what the judge replaced
    run = str(row.get("source_uid") or "").startswith("run:")
    # A game's own name: the source's when it gives one, else the listed one (the Importance helpers name a Big game, game-card 39).
    out = {"source_url": f["source_url"], "sport": f.get("sport"), "team_ids": f.get("team_ids"), "occasion": f.get("occasion") or row.get("occasion"),
           "status": f["status"]}
    title, old_title = f["title"], row.get("title") or ""
    shortened = len(title) > TITLE_MAX >= len(old_title) and not f.get("game")
    out["title"] = old_title if shortened or kept("title") else title
    day = f["event_date"]
    out["event_date"] = row["event_date"] if kept("event_date") else min(str(row["event_date"])[:10], day) if run else day
    start = kept("start_time")
    out["start_time"], out["all_day"] = (row.get("start_time"), row.get("all_day")) if start else (f["start_time"], f["all_day"])
    out["end_at"] = row.get("end_at") if kept("end_at") else f["end_at"]
    place = f.get("location") and not kept("location")
    out["location"] = f["location"] if place else row.get("location")
    # The read's place id whenever it gives one, as before (a named place a read gives no name for still lands on it);
    # the judge writes its place's id with its place, so its fix keeps both.
    out["place_entry_id"] = row.get("place_entry_id") if kept("location") else \
        f.get("place_entry_id") or row.get("place_entry_id")

    # The About and the host's words. A read with no words ("" or none) says nothing of them.
    about, old_about, w, old_w = f.get("description"), row.get("description"), f.get("source_words") or None, row.get("source_words")
    said = old_w is not None and w is not None
    host_changed = said and half(w, 0) != "" and half(w, 0) != half(old_w, 0) and about
    if host_changed:
        out["about_written_at"] = None  # the host's newest words: whoever wrote the last, a later re-read may fill it
    if f.get("sport") and about and not same(out["location"], row.get("location")):
        out["description"] = about  # a game that moved says who hosts now
    elif host_changed:
        out["description"] = about
    elif row.get("about_written_at") is None and (len(about or "") >= len(old_about or "")
                                                   or (about and TIMED.search(about) and not TIMED.search(old_about or ""))):
        out["description"] = about
    else:
        out["description"] = old_about
    if said and half(w, 1) != "" and half(w, 1) != half(old_w, 1):
        out["photo_checked_at"] = None  # a new cover: the photo picker looks again
    out["source_words"] = old_w if w is None else \
        f"{half(w, 0) or half(old_w, 0)}.{half(w, 1) or half(old_w, 1)}"

    # A host's social post re-reading an Event listed from its own web page keeps that page and its price.
    social = SOCIAL_LINK.search(f["source_url"] or "") and row.get("source_url") and not SOCIAL_LINK.search(row["source_url"])
    if social:
        out["source_url"] = row["source_url"]
    out["price"] = row.get("price") if kept("price") else (row.get("price") if social else None) or f.get("price") or row.get("price")
    out["ages"] = row.get("ages") if kept("ages") else f.get("ages") or row.get("ages")
    out["signup_by"] = f.get("signup_by") or row.get("signup_by")
    out["for_gender"] = f.get("gender") or row.get("for_gender")
    out["collab_entry_ids"] = f.get("collab_entry_ids") or row.get("collab_entry_ids") or []
    # Once a public page lists it, it stays everyone's.
    out["followers_only"] = f.get("followers_only") is True and row.get("followers_only") is not False
    out["activity_team"] = f.get("activity_team") or row.get("activity_team")
    out["activity_name"] = f.get("activity_name") or row.get("activity_name")
    # A meet's schools (town-feed 95): a read adds, and a morning the league read in part drops none.
    out["meet_teams"] = sorted(set(f.get("meet_teams") or []) | set(row.get("meet_teams") or [])) or None
    out["category"] = row.get("category") or f.get("category")
    # Moved: the day it is written for, which a judge's kept date fix decides, not the day the source says.
    moved = not run and str(row["event_date"])[:10] != str(out["event_date"])[:10]
    out["shows_from"] = f["shows_from"] if moved or not row.get("shows_from") else str(row["shows_from"])[:10]
    return out


def by_describe(row, f):
    """The describe helper's About, price and age: an About only where nobody wrote one (stamped written), price and age
    over a source's."""
    out = {k: f[k] for k in ("price", "ages") if f.get(k)}
    if f.get("description") and row.get("about_written_at") is None:
        out["description"] = f["description"]
    return out


def by_audience(row, f):
    """The audience helpers' word, only where no age is, and their school visit, which is then no longer followers only: its
    rule (private.events_shown_to) reaches the school's followers and the families still choosing (town-feed 109)."""
    out = {"ages": f["ages"]} if f.get("ages") and not row.get("ages") else {}
    return {**out, "school_visit": True, "followers_only": False} if f.get("school_visit") else out


def by_tag(row, f):
    """The tag helper's interests and words, and the category only where there is none."""
    out = {k: f[k] for k in ("interests", "what") if k in f}
    if f.get("category") and not row.get("category"):
        out["category"] = f["category"]
    return out


WRITERS = {"source": by_source, "describe": by_describe, "audience": by_audience, "tag": by_tag}


def decide(row, writer, facts):
    """Every fact `writer` speaks for, as it should stand on `row` once written."""
    return WRITERS[writer](row, facts)


def changed(row, decided):
    """The decided columns that differ from what `row` holds, or None."""
    out = {k: v for k, v in decided.items() if not same(row.get(k), v)}
    return out or None


def change(row, writer, facts):
    """The columns to send for `writer`'s facts over `row` (what changes), or None."""
    return changed(row, decide(row, writer, facts))


# ---- self-tests: a listed row and a re-read (or a helper's write) through the plan's interface

def _plan(items, existing):
    import write_judged as wj
    return wj.plan(items, existing, wj.TODAY, wj.INTERESTS)


def _sent(items, existing):
    """The plan's one write for the Event, as apply_judged gets it."""
    import write_judged as wj
    p = wj.payloads(_plan(items, existing))["p_events"]
    assert len(p) <= 1, p
    return p[0] if p else None


def _listed(**kw):
    import write_judged as wj
    return wj.listed(**{"title": "Plant Bingo", "event_date": "2026-10-24", "start_time": "4 PM", "end_at": "2026-10-24T18:30:00-05:00",
                        "location": "Milk & Honey Ciders", "place_entry_id": "milk-and-honey-ciders",
                        "source_name": "Milk & Honey Ciders", "source_url": "https://www.milkandhoneyciders.com/events",
                        "source_uid": "bingo", "shows_from": "2026-09-26", "category": "bars",
                        "description": "Plant bingo for Angel Reins Stable, $30.", "followers_only": False, **kw})


def _read(**kw):
    import write_judged as wj
    return wj.item(**{"source_uid": "bingo", **kw})


class FakeDb:
    """The database half, which holds no rule: listed_for_writer hands its rows over, apply_judged writes each Event as
    given (a listed one by its key, only the columns sent), and a helper's PATCH writes its columns."""

    def __init__(self):
        self.rows = []

    def rest(self, method, path, body=None, prefer=None):
        if path == "rpc/listed_for_writer":
            return [dict(r) for r in self.rows]
        if path == "rpc/apply_judged":
            for e in body["p_events"]:
                if e.get("plan") != PLAN:
                    raise AssertionError("apply_judged refuses an Event from a plan before writer_wins")
                e = {k: v for k, v in e.items() if k != "plan"}
                row = next((r for r in self.rows if (r["source_name"], r["source_uid"]) == (e["source_name"], e["source_uid"])), None)
                if row:
                    row.update({k: v for k, v in e.items() if k not in ("team_names", "team_shorts")})
                else:
                    e = dict(e, for_gender=e.pop("gender", None))
                    self.rows.append(dict(e, id=f"e{len(self.rows)}", about_written_at=None, judge_was={},
                                          found=True, review_reason=None, mentions=[], cancelled_at=None))
            return {"events": len(body["p_events"]), "added": {"events": [], "news": []}}
        if method == "PATCH" and path.startswith("club_events?id=eq."):
            next(r for r in self.rows if r["id"] == path.split("eq.")[1]).update(body)
            return []
        raise AssertionError(f"not faked: {method} {path}")


def t_two_mornings():
    """An Event listed, the describe helper writes its About, the source is re-read with a longer About and a moved date:
    the second morning keeps the helper's About and takes the new date and show-from day."""
    import write_judged as wj
    db = FakeDb()
    first = _read(blurb="Plant bingo.")
    wj.apply(dict(_plan([first], wj.listed_in_db(db)), teams_checked=True), db)
    row, = db.rows
    assert (row["event_date"], row["shows_from"], row["description"]) == ("2026-10-24", "2026-09-26", "Plant bingo."), row
    about = "Bingo with plants as prizes; every game helps Angel Reins Stable."
    write = change(row, "describe", {"description": about})
    assert write == {"description": about}, write
    db.rest("PATCH", f"club_events?id=eq.{row['id']}", {**write, "about_written_at": "2026-10-14T06:00:00-05:00"})
    moved = _read(start="2026-10-31T16:00:00-05:00", end=None,
                  blurb="Plant bingo for Angel Reins Stable: $30 a card, plants for prizes, cider from the taproom.")
    sent = _sent([moved], wj.listed_in_db(db))
    assert sent == {"plan": PLAN, "source_name": "Milk & Honey Ciders", "source_uid": "bingo", "event_date": "2026-10-31",
                    "end_at": None, "shows_from": "2026-10-03"}, sent
    wj.apply(dict(_plan([moved], wj.listed_in_db(db)), teams_checked=True), db)
    assert (db.rows[0]["event_date"], db.rows[0]["description"]) == ("2026-10-31", about), db.rows[0]
    assert _sent([moved], wj.listed_in_db(db)) is None, "a third read of the same page changes nothing"


def t_a_judge_fix_stays_fixed():
    """The feed judge fixed the place, title and time; a re-read that still says what it replaced keeps the fix, and a
    source that changed it since wins (the La Playette's Meat Raffle, 2026-11-28)."""
    fixed = _listed(title="Plant Bingo Night", start_time="5 PM", location="Milk & Honey Ciders, Taproom",
                    judge_was={"title": "Plant Bingo", "start_time": "4 PM", "location": "Milk & Honey Ciders"})
    assert _sent([_read()], [fixed]) is None, "the same misread: the fix stays"
    sent = _sent([_read(title="Plant Bingo Bash", start="2026-10-24T18:00:00-05:00", place="The Barn")], [fixed])
    assert (sent["title"], sent["start_time"], sent["location"]) == ("Plant Bingo Bash", "6 PM", "The Barn"), sent
    # Without the stamp, the same re-read undoes the fix: what happened before.
    plain = _sent([_read()], [dict(fixed, judge_was={})])
    assert (plain["title"], plain["start_time"]) == ("Plant Bingo", "4 PM"), plain


def t_rules_moved_from_the_database():
    """The rules apply_judged held (20261126225250), now the plan's: each listed row and re-read, and the change sent."""
    sent = lambda read, **row: _sent([_read(**read)], [_listed(**row)]) or {}
    # A show open for days keeps its first day; a dated Event moves.
    run = dict(source_uid="run:Plant Bingo", event_date="2026-10-20", shows_from="2026-10-06")
    assert "event_date" not in sent({"source_uid": "run:Plant Bingo"}, **run), "a show keeps its first day"
    assert sent({"start": "2026-10-25T16:00:00-05:00"})["event_date"] == "2026-10-25"
    # A read with no place keeps it.
    assert "location" not in sent({"place": ""}), "an empty place keeps the old one"
    # The About: a longer one fills one nobody wrote, a shorter one doesn't, and one we wrote stays.
    longer = "Plant bingo for Angel Reins Stable, $30 a card, with plants for prizes."
    assert sent({"blurb": longer})["description"] == longer
    assert "description" not in sent({"blurb": "Bingo."})
    assert "description" not in sent({"blurb": longer}, about_written_at="2026-10-01T00:00:00Z"), "ours stays"
    assert sent({"blurb": "Doors at 4pm."}, description="A long About with no time in it at all.")["description"] == "Doors at 4pm.", \
        "the host's words that give a time fill one nobody wrote (watch-every-place 50)"
    # A game that moved says who hosts now, over an About we wrote (watch-every-place 50).
    listed_game = _listed(sport="Girls Basketball · MS", about_written_at="2026-10-01T00:00:00Z")
    read = lambda **kw: dict(_plan([_read(blurb="Kennedy hosts.", **kw)], [])["events"][0]["row"],
                             sport="Girls Basketball · MS", status="approved")
    assert change(listed_game, "source", read(place="The Barn"))["description"] == "Kennedy hosts."
    assert "description" not in (change(listed_game, "source", read()) or {}), "not moved: ours stays"
    # The host's own words changed: the newest About, though ours was there; a new cover asks for a photo look.
    host = sent({"blurb": "Bingo.", "source_words": "bbbb.cccc"}, source_words="aaaa.cccc", about_written_at="2026-10-01T00:00:00Z")
    assert (host["description"], host["about_written_at"], host["source_words"]) == ("Bingo.", None, "bbbb.cccc"), host
    assert "photo_checked_at" not in host
    cover = sent({"source_words": ".dddd"}, source_words="aaaa.cccc", photo_checked_at="2026-10-02T00:00:00Z")
    assert cover["photo_checked_at"] is None and cover["source_words"] == "aaaa.dddd", cover
    assert "source_words" not in sent({}, source_words="aaaa.cccc"), "a read with no words keeps them"
    # Price, age and gender: a re-read that doesn't say keeps them.
    kept = sent({}, price="$30", ages="21+", for_gender="female")
    assert not {"price", "ages", "for_gender"} & set(kept), kept
    assert sent({"price": "$35"}, price="$30")["price"] == "$35"
    # The last day to sign up: a source's when it says one, else the listed one (watch-every-place 51).
    assert sent({"signup_by": "2026-10-20"})["signup_by"] == "2026-10-20"
    assert "signup_by" not in sent({}, signup_by="2026-10-20"), "a re-read that doesn't say keeps it"
    assert sent({"signup_by": "2026-10-21"}, signup_by="2026-10-20")["signup_by"] == "2026-10-21"
    # Once public, it stays everyone's; the first category stands; the show-from day stays unless the date moved.
    assert "followers_only" not in sent({"followers_only": True}, followers_only=False)
    assert "category" not in sent({"interest": "live_music"})
    assert "shows_from" not in sent({"size": "big"})
    # Its status is the plan's: a misread its source changed goes back to Review, an admin's call stands.
    assert sent({"start": "2026-10-25T16:00:00-05:00"}, status="rejected", review_reason="wrong_when")["status"] == "pending"
    assert "status" not in sent({}, status="rejected", review_reason="other")
    assert "status" not in sent({}, status="pending"), "a re-read never puts a waiting Event live (event_check.py does)"


def t_another_schools_copy_writes_the_listed_row():
    """Bound lists one meet under one id on every school in it (game-card 19): the re-read writes the listed row, under
    its own source, where the database's key once made it a second row (15 live on 2026-11-29)."""
    sent = _sent([_read(source_name="Tech High School", start="2026-10-24T17:00:00-05:00")], [_listed()])
    assert (sent["source_name"], sent["source_uid"], sent["start_time"]) == ("Milk & Honey Ciders", "bingo", "5 PM"), sent


def t_helpers_write_through_the_table():
    row = _listed(about_written_at=None, ages=None)
    assert change(row, "describe", {"description": "Bingo with plants.", "price": "$30"}) == \
        {"description": "Bingo with plants.", "price": "$30"}
    assert change(dict(row, about_written_at="2026-10-01T00:00:00Z"), "describe", {"description": "Bingo."}) is None, \
        "an About the judge or the cleaning wrote stays"
    assert change(row, "audience", {"ages": "Adults"}) == {"ages": "Adults"}
    assert change(dict(row, ages="21+"), "audience", {"ages": "Adults"}) is None, "a source's age wins"
    assert change(dict(row, ages="21+", followers_only=True), "audience", {"ages": "Teens", "school_visit": True}) == {
        "school_visit": True, "followers_only": False}, "a school visit is its families', not its followers' alone"
    assert change(row, "tag", {"interests": ["bars"], "category": "live_music"}) == {"interests": ["bars"]}
    assert change(dict(row, category=None), "tag", {"interests": ["bars"], "category": "bars"}) == \
        {"interests": ["bars"], "category": "bars"}
    assert set(TABLE) == {"host", "title", "time", "date", "place", "About", "price", "sign-up date", "who it's for", "status",
                          "show-from day", "category"}, "every fact of a listed Event has its row"


def t_review_fixes():
    """The code review's fixes (codebase-health-3 fix-0204): each as the database wrote it before this ticket."""
    sent = lambda read, **row: _sent([_read(**read)], [_listed(**row)]) or {}
    # The judge moved Plant Bingo from the 24th to the 31st, and its page still says the 24th: the fix stays, and so
    # does the show-from day it shows from, not an earlier one worked out from the 24th.
    judged = dict(event_date="2026-10-31", shows_from="2026-10-03", end_at=None, judge_was={"event_date": "2026-10-24"})
    assert not {"event_date", "shows_from"} & set(sent({"end": None}, **judged)), sent({"end": None}, **judged)
    # A game that moved, whose host's words changed too: the schedule's About, and it is no longer ours, so a later
    # re-read may fill it (about_written_at cleared, as the database did).
    listed_game = _listed(sport="Girls Basketball · MS", about_written_at="2026-10-01T00:00:00Z", source_words="aaaa.cccc")
    read = dict(_plan([_read(blurb="Kennedy hosts.", place="The Barn", source_words="bbbb.cccc")], [])["events"][0]["row"],
                sport="Girls Basketball · MS", status="approved")
    moved = change(listed_game, "source", read)
    assert (moved["description"], moved["about_written_at"]) == ("Kennedy hosts.", None), moved
    # A read that names no place but gives the place's id: the id is taken, as before.
    named = dict(_plan([_read(place="")], [])["events"][0]["row"], place_entry_id="milk-and-honey-taproom", status="approved")
    assert change(_listed(), "source", named)["place_entry_id"] == "milk-and-honey-taproom"
    # The judge's place fix keeps its place's id too.
    fixed = _listed(location="Milk & Honey Ciders, Taproom", place_entry_id="taproom",
                    judge_was={"location": "Milk & Honey Ciders, 11738 County Road 51"})
    assert not {"location", "place_entry_id"} & set(change(fixed, "source", dict(named, place_entry_id="milk-and-honey-ciders",
                                                       location="Milk & Honey Ciders, 11738 County Road 51")) or {})
    # A read with empty words, over an Event that has none: nothing ("." was sent).
    assert "source_words" not in sent({"source_words": ""}, source_words=None)


def t_the_dry_run_says_each_change():
    """Spec story 6: the dry run says what each listed Event will change, and counts only those it sends a change for."""
    import contextlib, io
    import write_judged as wj
    moved, same_read = _read(start="2026-10-31T16:00:00-05:00", end=None), _read(source_uid="quiz", title="Trivia")
    listed = [_listed(), _listed(source_uid="quiz", title="Trivia")]
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        wj.report([moved, same_read], _plan([moved, same_read], listed))
    said = out.getvalue()
    assert "update 1 already listed" in said, said
    assert "[change] 2026-10-24 'Plant Bingo': event_date '2026-10-24' -> '2026-10-31'" in said, said
    assert "'Trivia':" not in said.split("[judged] the SQL")[1], "nothing sent, nothing said"


def t_each_limit_is_one_number():
    """The writer, the describe step, the tag and audience steps and the readers hold an Event's facts to FIELDS
    (codebase-health-3 12): a price of 100 letters comes through whole, one of 101 is cut; a 24-letter "what" stays."""
    import write_judged as wj, morning, audience, read_events
    assert set(FIELDS) == {"title", "news title", "news line", "deal line", "our about", "description", "price", "what", "ages",
                           "for_gender"}
    assert (FIELDS["title"]["max"], FIELDS["news title"]["max"], FIELDS["news line"]["max"], FIELDS["deal line"]["max"],
            FIELDS["our about"]["max"], FIELDS["description"]["max"], FIELDS["price"]["max"], FIELDS["what"]["max"]) == (
                40, 30, 75, 160, 200, 1000, 100, 24), "no limit's value changes"
    price = "Free for Outdoor U members and CSB+SJU students; $10 per person or $20 per family for nonmembers, " + "abc"
    row = lambda **kw: _plan([_read(**kw)], [])["events"][0]["row"]
    assert len(price[:100]) == 100 and row(price=price[:100])["price"] == price[:100], "100 letters come whole"
    assert row(price=price + "d")["price"].endswith("…"), "101 letters are cut"
    assert row(blurb="Bingo night. " * 90)["description"] == ("Bingo night. " * 77).strip(), "the About stops at 1,000"
    assert morning.what_words("A" * 24) and morning.what_words("A" * 25) is None
    assert audience.WORDS == FIELDS["ages"]["words"] and wj.gender_of("women") in FIELDS["for_gender"]["words"]
    assert all(wj.ages_of(w) in FIELDS["ages"]["shapes"] for w in ("adults 21+ only", "ages 6 to 14", "ages 12 and under"))
    # A game's title gives up its extras at the same 40, then names both teams however long (event-of-the-day 03).
    assert read_events.game_title(
        ["Litchfield-Dassel-Cokato MS", "Sauk Rapids-Rice MS"], "Girls Basketball", "8th grade") \
        == "Litchfield Girls Basketball vs Sauk Rapids · 8th"
    assert read_events.news_line("Short one. Then " + "x" * 70) == "Short one."
    for script in ("write_judged", "morning", "read_events", "audience"):
        text = (Path(__file__).parent / f"{script}.py").read_text()
        own = re.findall(r"^\w*(?:TITLE|PRICE|ABOUT|WHAT)\w*_MAX = \d+|clip\([\w.\"'()]+, \d+\)|limit=\d+\)", text, re.M)
        assert not own, f"{script}.py keeps its own number: {own}"


def t_briefs_name_their_limits():
    """Each brief that writes a field names its limit, and no other (codebase-health-3 12): a number that drifts from
    FIELDS fails, and so does a brief that names none."""
    assert brief_faults() == [], brief_faults()
    judge = (MODELS / "judge.md").read_text()
    drifted = {"judge.md": judge.replace("100 characters at most", "60 characters at most")}
    assert brief_faults(drifted) == ["judge.md: names 60 characters, no field it writes has that limit",
                                     "judge.md: price's 100 characters are not named"], brief_faults(drifted)
    assert brief_faults({"audience.md": "Give each Event `Kids` or `Teens`."})[:1] == \
        ["audience.md: ages's word 'Older adults' is not named"]


TESTS = [t_two_mornings, t_review_fixes, t_the_dry_run_says_each_change, t_a_judge_fix_stays_fixed,
         t_rules_moved_from_the_database, t_another_schools_copy_writes_the_listed_row, t_helpers_write_through_the_table,
         t_each_limit_is_one_number, t_briefs_name_their_limits]


def selftest():
    failed = 0
    for t in TESTS:
        try:
            t()
        except Exception as e:
            failed += 1
            print(f"FAIL {t.__name__}: {type(e).__name__}: {e}")
    print(f"writer_wins.py selftest: {len(TESTS) - failed} passed, {failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        selftest()
    if sys.argv[1:] == ["fields"]:  # the table, for the database's story
        sys.exit(print(json.dumps(FIELDS, ensure_ascii=False)))
    sys.exit(__doc__)
