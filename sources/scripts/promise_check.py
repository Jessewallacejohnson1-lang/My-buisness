#!/usr/bin/env python3
"""The Promise check (BP app learning-loops 30 and 31): every Department's Promises read against the live database,
each one kept, broken or not checked. No Claude runs; the Nightly job on Jesse's Mac starts it before the loops.

    python3 sources/scripts/promise_check.py             a line per Promise, then a line per Department:
                                                         "<Department>: N of M kept, B broken, U not checked"
    python3 sources/scripts/promise_check.py --json      the same answers as one JSON document, nothing else printed
    python3 sources/scripts/promise_check.py --promises  the Promise files as JSON, each with the read the check sends
                                                         and its problems (supabase/tests/promises.test.mjs reads this)
    python3 sources/scripts/promise_check.py --selftest  no network
    --dir DIR                                            Promise files from DIR, not this checkout's supabase/promises

It exits 0 whenever it ran, whatever the answers; 1 when it found no Promise files.

A Promise is one file, supabase/promises/<department>/<promise>.sql, and its key is "<department>|<promise>" from those
two names (schools-and-teams|own-games): never rename one. The file:

    -- Department: Schools and teams          the folder's name is this in lower case with hyphens
    -- Promise: <one plain sentence that must always be true>
    -- From: <the resolved ticket, the neighbour's Miss or the data-audit finding it came from>
    -- (any notes)
    -- == check
    <one select that lists what breaks it, a column `id` in each row; no rows means kept>
    -- == bad example                         or "-- == bad example (3 rows)" when the check must list 3 for it
    <SQL that puts rows in a clean database that break it; rows that keep it may sit beside them>

The check reads every Town the app has: a Town's name or id in the sentence or the check is a problem. GitHub's
database stories put each bad example in and the check must list just its rows (1 unless it says); without it the
check lists nothing.

Live, each check is one read-only read as the dashboard's read role (Composio's SUPABASE_RUN_READ_ONLY_QUERY: it can
read every table and write nothing), one Promise at a time, and the database itself stops a read at 10 s. A public
function a check calls needs `grant execute ... to supabase_read_only_user` in a migration. The whole check ends
inside 5 minutes. A read that errors, times out or never ran is "not checked", never "kept". It writes nothing.
"""
import json, re, sys, time
from datetime import datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROMISES = HERE.parents[1] / "supabase" / "promises"
TOWNS = HERE.parent / "towns"
PROJECT = "lxdgwhvqjqmqliobwjpi"  # Block Party's Supabase project (docs/rules/identifiers.md)
PER, WHOLE, SHOW = 10, 300, 5  # seconds one read may take, seconds the whole check may take, ids kept of a broken one
GRACE = 20  # seconds past PER one call may take: the Composio CLI's start and the way there and back


def town_words(folder):
    """Each Town's id, name, photo folder and ZIP codes, as its town file has them (sources/towns/<id>.yaml). Read
    without the yaml library: GitHub's database job, which asks for --promises, has only Python's own."""
    words = set()
    for p in sorted(Path(folder).glob("*.yaml")):
        text = p.read_text(encoding="utf-8")
        words.add(p.stem)
        words.update(re.findall(r"(?m)^(?:display|photo_slug):\s*['\"]?(.+?)['\"]?\s*$", text))
        for zips in re.findall(r"(?m)^zips:\s*\[(.*?)\]", text):
            words.update(z.strip(" '\"") for z in zips.split(","))
    return words - {""}


def names_town(text, words):
    """The first Town word `text` names, or None: its letters and digits in order, anything or nothing between them
    ("St Joseph", 'st-joseph-joes'), and never inside a longer word ("Rice" is not in "price")."""
    for word in sorted(words):
        parts = re.findall(r"[a-z0-9]+", word.lower())
        if parts and re.search(r"(?<![a-z0-9])" + r"[^a-z0-9]*".join(parts) + r"(?![a-z0-9])", text.lower()):
            return word
    return None


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def read(path):
    """One Promise file as a dict; a part it lacks is ''."""
    head, *parts = re.split(r"(?m)^-- == (.+?)\s*$", Path(path).read_text(encoding="utf-8"))
    said = dict(re.findall(r"(?m)^-- (Department|Promise|From): (.+?)\s*$", head))
    part = dict(zip(parts[::2], (p.strip() for p in parts[1::2])))
    bad = next((name for name in part if re.fullmatch(r"bad example( \(\d+ rows\))?", name)), "")
    return {"key": f"{Path(path).parent.name}|{Path(path).stem}", "department": said.get("Department", ""),
            "sentence": said.get("Promise", ""), "from": said.get("From", ""),
            "check": part.get("check", "").rstrip(";").rstrip(), "bad": part.get(bad, ""),
            "bad_rows": int((re.findall(r"\d+", bad) or [1])[0])}


def load(folder):
    """Every Promise under `folder`, by key."""
    return [read(p) for p in sorted(Path(folder).glob("*/*.sql"))]


def problems(p, towns):
    """What is wrong with a Promise's file, in words; [] for none. A Promise with a problem is never read live."""
    out = []
    if not p.get("department") or not p.get("sentence"):
        out.append("names no Department or has no sentence")
    elif slug(p["department"]) != p["key"].split("|")[0]:
        out.append(f"its folder is not its Department's name ({slug(p['department'])})")
    if not p.get("from"):
        out.append("never says where it came from (a resolved ticket, a neighbour's Miss, a data-audit finding)")
    bare = re.sub(r"--[^\n]*", "", p.get("check", ""))
    if not re.match(r"\s*(select|with)\b", bare, re.I) or ";" in bare:
        out.append("its check is not one select")
    if not p.get("bad"):
        out.append("has no bad example: nothing proves its check can fail")
    town = names_town(p.get("sentence", "") + "\n" + bare, towns)
    if town:
        out.append(f"names a Town ({town}): a check reads every Town the app has")
    return out


def sql_for(p):
    """The one read sent for a Promise: the database's own time limit for this read alone, then how many rows the
    check lists and the first SHOW ids. The database test runs this same text."""
    return (f"set local statement_timeout = '{PER}s'; with broken as (\n{p['check']}\n) select (select count(*) from "
            f"broken) as n, array(select id::text from broken order by 1 limit {SHOW}) as ids")


def why_not(ex, limit):
    """Why a read was not checked, in a line: the database's own words, without any value it quotes from a row."""
    text = str(ex)
    if "57014" in text:
        return f"the read took over {PER} s"
    if "timed out" in text:
        return f"no answer in {limit:g} s"
    said = re.search(r"ERROR:\s*(.*)", text)
    line = (said.group(1) if said else text).splitlines()[0] if text.strip() else type(ex).__name__
    return line.split(': "')[0].strip()[:160]


def answers(promises, read, towns, clock=time.monotonic):
    """One answer per Promise, in order, one read at a time: kept (no rows), broken (the count and up to SHOW ids) or
    not checked (why). `read(sql, limit)` gives (count, ids) or raises. Whatever goes wrong with a Promise's file or
    its read, it is not checked, never kept, and the next Promise still gets its turn while the WHOLE seconds last."""
    start, out = clock(), []
    for p in promises:
        a = {"key": p["key"], "department": p["department"], "sentence": p["sentence"], "from": p["from"],
             "answer": "not checked", "count": None, "ids": [], "why": None, "seconds": 0.0}
        wrong = problems(p, towns)
        began = clock()
        limit = min(PER + GRACE, WHOLE - (began - start))
        if wrong:
            a["why"] = "its file " + "; ".join(wrong)
        elif limit <= 0:
            a["why"] = f"the check's {WHOLE // 60} minutes ran out before its turn"
        else:
            try:
                count, ids = read(sql_for(p), limit)
                a.update(answer="broken" if int(count) else "kept", count=int(count), ids=[str(i) for i in ids])
            except Exception as ex:  # anything at all: not checked is never kept
                a["why"] = why_not(ex, limit)
            a["seconds"] = round(clock() - began, 1)
        out.append(a)
    return out


def departments(found):
    """Each Department's count of its answers, by name."""
    out = {}
    for a in found:
        d = out.setdefault(a["department"], {"department": a["department"], "promises": 0, "kept": 0, "broken": 0,
                                             "not_checked": 0})
        d["promises"] += 1
        d[a["answer"].replace(" ", "_")] += 1
    return [out[name] for name in sorted(out)]


def lines(found):
    """What a person reads: a line per Promise, then each Department's line."""
    out = []
    for a in sorted(found, key=lambda a: (a["department"], a["key"])):
        more = ""
        if a["answer"] == "broken":
            rest = a["count"] - len(a["ids"])
            more = f" {a['count']} break it: {', '.join(a['ids'])}" + (f" and {rest} more" if rest > 0 else "")
        elif a["answer"] == "not checked":
            more = f" Why: {a['why']}"
        out.append(f"{a['answer']:<13}{a['department']}: {a['sentence']}{more}")
    return out + [f"{d['department']}: {d['kept']} of {d['promises']} kept, {d['broken']} broken, "
                  f"{d['not_checked']} not checked" for d in departments(found)]


def document(found, at, seconds):
    """--json's one document: what ticket 32's Nightly job step keeps as the night's answers."""
    return {"checked_at": at.isoformat(), "seconds": round(seconds, 1), "promises": found, "departments": departments(found)}


def read_live(sql, limit):
    """(count, ids) of one check on the live database: one read-only read through Composio, `limit` seconds in all.
    A Composio hiccup (no answer of the database's own) is asked once more in what is left; the database's error
    never is."""
    import composio
    began = time.monotonic()
    for last in (False, True):
        try:
            data = composio.execute("SUPABASE_RUN_READ_ONLY_QUERY", {"ref": PROJECT, "query": sql},
                                    timeout=max(1, limit - (time.monotonic() - began)))
            break
        except composio.ComposioError as ex:
            if last or "ERROR:" in str(ex) or "timed out" in str(ex):
                raise
    rows = data.get("result", data.get("rows")) if isinstance(data, dict) else data
    return int(rows[0]["n"]), list(rows[0]["ids"])


def selftest():
    import tempfile
    results = []

    def check(ok, what):
        results.append((bool(ok), what))

    words = town_words(TOWNS)
    check({"st-joseph-mn", "St. Joseph", "st-joseph", "56374"} <= words,
          f"a Town's words are its id, its name, its photo folder and its ZIP codes, from its town file: {sorted(words)}")
    good = ("-- Department: Schools and teams\n-- Promise: A school page shows only its own games.\n-- From: school-feed 08\n"
            "-- a note\n\n-- == check\nselect id from public.teams where false\n\n-- == bad example\ninsert into t values (1);\n")
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "schools-and-teams"
        folder.mkdir()
        (folder / "own-games.sql").write_text(good)
        (folder / "no-example.sql").write_text(good.split("-- == bad example")[0])
        (folder / "in-town.sql").write_text(good.replace("where false", "where town = 'St Joseph'"))
        (folder / "two-reads.sql").write_text(good.replace("where false", "where false; select 1"))
        (folder / "a-write.sql").write_text(good.replace("select id from public.teams where false", "delete from public.teams"))
        (Path(tmp) / "groups").mkdir()
        (Path(tmp) / "groups" / "elsewhere.sql").write_text(good.replace("-- From: school-feed 08\n", ""))
        (folder / "three-rows.sql").write_text(good.replace("-- == bad example", "-- == bad example (3 rows)"))
        (Path(tmp) / "README.md").write_text("not a Promise")
        got = {p["key"]: p for p in load(tmp)}
    one = got.get("schools-and-teams|own-games", {})
    check(sorted(got) == ["groups|elsewhere", "schools-and-teams|a-write", "schools-and-teams|in-town",
                          "schools-and-teams|no-example", "schools-and-teams|own-games", "schools-and-teams|three-rows",
                          "schools-and-teams|two-reads"],
          f"one Promise per .sql file, its key the folder and the file's name: {sorted(got)}")
    check((one.get("department"), one.get("sentence"), one.get("from"), one.get("check"), one.get("bad"))
          == ("Schools and teams", "A school page shows only its own games.", "school-feed 08",
              "select id from public.teams where false", "insert into t values (1);"),
          f"a Promise is its Department, its sentence, where it came from, its check and its bad example: {one}")
    check(problems(one, words) == [], f"a whole Promise has no problem: {problems(one, words)}")
    three = got.get("schools-and-teams|three-rows", {})
    check((one.get("bad_rows"), three.get("bad_rows"), three.get("bad")) == (1, 3, "insert into t values (1);"),
          f"a bad example says how many rows the check must list for it, 1 when it says none: {three}")
    for key, word in (("schools-and-teams|no-example", "no bad example"), ("schools-and-teams|in-town", "names a Town"),
                      ("schools-and-teams|two-reads", "one select"), ("schools-and-teams|a-write", "one select"),
                      ("groups|elsewhere", "says where it came from"), ("groups|elsewhere", "folder")):
        said = problems(got.get(key, {}), words)
        check(any(word in s for s in said), f"{key}: a problem says {word!r}: {said}")
    check(names_town("select 1 from x where slug = 'st-joseph-joes'", words) and names_town("zip 56374", words)
          and not names_town("select first_joseph, price from stores", {"St. Joseph", "Rice"}),
          "a Town is named by its words apart, however they are joined; never by letters inside another word")

    sent = sql_for({"check": "select id from t -- its last line is a note"})
    check(sent == "set local statement_timeout = '10s'; with broken as (\nselect id from t -- its last line is a note\n) "
                  "select (select count(*) from broken) as n, array(select id::text from broken order by 1 limit 5) as ids",
          f"the read a check sends: the 10 s limit, then how many rows break it and the first 5 ids: {sent!r}")

    def promise(name, **more):
        return {**one, "key": f"schools-and-teams|{name}", "sentence": f"{name} holds.", **more}

    asked = []

    def ask(canned):
        """A stand-in for the live read: each call takes the next answer; an exception is raised."""
        left = list(canned)

        def one_read(sql, limit):
            asked.append((sql, limit))
            got = left.pop(0)
            if isinstance(got, Exception):
                raise got
            return got
        return one_read

    ids = [f"k {n}" for n in range(5)]
    got = answers([promise("a"), promise("b")], ask([(0, []), (50, ids)]), words)
    check([(a["key"], a["answer"], a["count"], a["ids"], a["why"]) for a in got]
          == [("schools-and-teams|a", "kept", 0, [], None), ("schools-and-teams|b", "broken", 50, ids, None)]
          and [x for x in asked] == [(sql_for(one), PER + GRACE)] * 2,
          f"no rows is kept; rows are broken, with the count and the ids; each read gets its own limit: {got}")
    late = RuntimeError('SUPABASE_RUN_READ_ONLY_QUERY: Bad request: Failed to run sql query: ERROR:  57014: canceling '
                        'statement due to statement timeout')
    hung = RuntimeError("composio execute: Command '['composio', 'execute']' timed out after 30 seconds")
    got = answers([promise("a"), promise("b")], ask([late, hung]), words)
    check([(a["answer"], a["count"], a["why"]) for a in got]
          == [("not checked", None, "the read took over 10 s"), ("not checked", None, "no answer in 30 s")],
          f"eval 4: a check made to time out reads not checked, never kept, whichever side stops it: {got}")
    refused = RuntimeError("SUPABASE_RUN_READ_ONLY_QUERY: Bad request: Failed to run sql query: ERROR:  42501: permission "
                           "denied for function school_feed\n\nHINT: none")
    quoted = RuntimeError('X: ERROR:  22P02: invalid input syntax for type uuid: "a neighbour\'s words"')
    got = answers([promise("a"), promise("b"), promise("c"), promise("d")], ask([refused, quoted, None, ("many", ids)]), words)
    check([a["answer"] for a in got] == ["not checked"] * 4
          and got[0]["why"] == "42501: permission denied for function school_feed"
          and got[1]["why"] == "22P02: invalid input syntax for type uuid" and got[2]["why"] and got[3]["why"],
          f"a read that errors or answers no count is not checked; its why is the database's words, never a row's: {got}")
    del asked[:]
    got = answers([promise("a", bad=""), promise("b")], ask([(0, [])]), words)
    check([(a["answer"], a["why"]) for a in got] == [
        ("not checked", "its file has no bad example: nothing proves its check can fail"), ("kept", None)] and len(asked) == 1,
          f"a Promise whose file has a problem is not read and not checked; the next one still is: {got}")
    del asked[:]
    clock = iter(range(0, 10000, 95))  # each look at the clock is 95 s on: the second read starts at 285 s
    got = answers([promise(n) for n in "abcd"], ask([(0, [])] * 4), words, clock=lambda: next(clock))
    check([a["answer"] for a in got] == ["kept", "kept", "not checked", "not checked"]
          and [limit for _, limit in asked] == [PER + GRACE, 15] and "5 minutes" in got[3]["why"],
          f"the whole check ends inside 5 minutes: a read gets no more than the time left, and none after it: "
          f"{[(a['answer'], a['why']) for a in got]} {[limit for _, limit in asked]}")

    mixed = answers([promise("a"), promise("b"), promise("c"), promise("d", key="groups|d", department="Groups")],
                    ask([(0, []), (7, ids), late, (0, [])]), words)
    said = lines(mixed)
    check(said[-2:] == ["Groups: 1 of 1 kept, 0 broken, 0 not checked",
                        "Schools and teams: 1 of 3 kept, 1 broken, 1 not checked"]
          and said[:4] == ["kept         Groups: d holds.", "kept         Schools and teams: a holds.",
                           "broken       Schools and teams: b holds. 7 break it: k 0, k 1, k 2, k 3, k 4 and 2 more",
                           "not checked  Schools and teams: c holds. Why: the read took over 10 s"],
          f"a line per Promise, then a line per Department, both by name: {said}")
    doc = document(mixed, datetime(2026, 12, 29, 11, 0, tzinfo=timezone.utc), 12.34)
    check(json.loads(json.dumps(doc)) == doc and doc["checked_at"] == "2026-12-29T11:00:00+00:00" and doc["seconds"] == 12.3
          and doc["departments"] == [{"department": "Groups", "promises": 1, "kept": 1, "broken": 0, "not_checked": 0},
                                     {"department": "Schools and teams", "promises": 3, "kept": 1, "broken": 1, "not_checked": 1}]
          and sorted(doc["promises"][1]) == ["answer", "count", "department", "from", "ids", "key", "seconds", "sentence", "why"],
          f"--json: when, how long, each Promise's answer and each Department's count: {doc['departments']}")

    import composio
    live_cli, sent = composio._cli, []

    def cli(stdouts):
        left = list(stdouts)

        def run(cmd, timeout):
            sent.append((cmd, timeout))
            return 0, left.pop(0), ""
        composio._cli = run
    try:
        cli(['{"successful": true, "data": {"result": [{"n": 2, "ids": ["a 1", "b 2"]}]}}'])
        got = read_live("select 1", 30)
        check(got == (2, ["a 1", "b 2"]) and sent[0][0][:2] == ["execute", "SUPABASE_RUN_READ_ONLY_QUERY"]
              and json.loads(sent[0][0][3]) == {"ref": PROJECT, "query": "select 1"} and round(sent[0][1]) == 30,
              f"the live read is one read-only query on the project, with its limit: {got} {sent}")
        del sent[:]
        cli(["Usage: composio [options]", '{"successful": true, "data": {"result": [{"n": 0, "ids": []}]}}'])
        check(read_live("select 1", 30) == (0, []) and len(sent) == 2 and sent[1][1] <= 30,
              "a Composio hiccup is asked once more, inside the same limit")
        del sent[:]
        cli(['{"successful": false, "error": "ERROR:  57014: canceling statement due to statement timeout"}'] * 2)
        try:
            read_live("select 1", 30)
            stopped = ""
        except composio.ComposioError as ex:
            stopped = str(ex)
        check("57014" in stopped and len(sent) == 1, f"the database's own answer is never asked again: {stopped} {len(sent)}")
    finally:
        composio._cli = live_cli

    real = load(PROMISES)
    bad = {p["key"]: problems(p, words) for p in real if problems(p, words)}
    check(real and not bad, f"this checkout's {len(real)} Promises have no problem: {bad}")
    import subprocess
    lost = subprocess.run([sys.executable, __file__, "--json", "--dir", str(PROMISES / "no-such-folder")],
                          capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=60)
    check(lost.returncode == 1 and not lost.stdout and "no Promise files" in lost.stderr,
          f"a folder with no Promise files stops the check, loudly: never a night with nothing to say: {lost.stderr.strip()}")

    for ok, what in results:
        print(("ok   " if ok else "FAIL ") + what)
    passed = sum(ok for ok, _ in results)
    print(f"{passed} passed, {len(results) - passed} failed")
    sys.exit(0 if passed == len(results) else 1)


if __name__ == "__main__":
    args = sys.argv[1:]
    folder = Path(args.pop(args.index("--dir") + 1)) if "--dir" in args[:-1] else PROMISES
    args = [a for a in args if a != "--dir"]
    if args == ["--selftest"]:
        selftest()
    elif args == ["--promises"]:
        towns = town_words(TOWNS)
        print(json.dumps([{**p, "sql": sql_for(p), "problems": problems(p, towns)} for p in load(folder)], indent=1))
    elif args in ([], ["--json"]):
        began, at = time.monotonic(), datetime.now(timezone.utc)
        promises = load(folder)
        if not promises:
            sys.exit(f"promise_check.py: no Promise files under {folder} (--dir DIR names the folder)")
        found = answers(promises, read_live, town_words(TOWNS))
        if args:
            print(json.dumps(document(found, at, time.monotonic() - began), indent=1))
        else:
            print("\n".join(lines(found)))
    else:
        sys.exit(__doc__)
