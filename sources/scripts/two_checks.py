#!/usr/bin/env python3
"""two_checks.py: Two-checks, the one way an agent asks two blind checks the same question and settles their answers
(BP app agent-architecture C; Jesse, 2026-11-09: data goes live when two separate agent checks agree).

  from two_checks import agree, told
  agree(question, item, checks=2, settle="both", agent=None, record=None)  True, False, a level, or None (waits)
  told(*answers)  checks that already answered (a helper's line in a file), for agree's `checks`
  record_sql(rows)  the rows `record` got, as one insert into private.two_check_splits for the caller's migration
  record_rest(db, rows)  the same rows through public.record_two_check_splits, for a step that writes through REST
  python3 sources/scripts/two_checks.py --selftest

Rules: `both` (every check says agree or yes; a reply that is neither word counts as disagree), `lower` (each answers
a level, the lowest counts) and `same` (each gives a value; the value when all give the same one, else False). A check
that fails or says nothing is down: no verdict. Another rule goes in RULES here.

private.two_check_splits.settle holds the rule's name, one of all three (`both`, `lower`, `same`; the table's own
migration comment, written before `same`, names two); `answers` and `verdict` are JSON, a `same` value's set of days
and starts as a list.
"""
import json
import re
import sys


YES, NO = {"agree", "yes", "true"}, {"disagree", "no", "false"}


def first_word(answer):
    lines = str(answer).strip().splitlines()
    return lines[0].split()[0].strip(".,:;!*").lower() if lines and lines[0].split() else ""


def as_yes(answer):
    """True or False; a reply that is neither word counts as no (the loops' rule, now everyone's)."""
    return answer if isinstance(answer, bool) else first_word(answer) in YES


def as_level(answer):
    """A whole number, or None (the reply counts as down: a level can't be guessed)."""
    if isinstance(answer, int) and not isinstance(answer, bool):
        return answer
    word = first_word(answer)
    return int(word) if word.isdigit() else None


# A rule reads each answer, then settles them all. A caller with another rule adds it here, never at home.
RULES = {
    "both": (as_yes, all),   # yes only when every check says yes
    "lower": (as_level, min),  # an ordered answer: the lowest counts, so the top needs every check
    "same": (lambda a: a.strip() if isinstance(a, str) else a,  # each gives a value (a date, a page): the one they
             lambda xs: xs[0] if len(set(xs)) == 1 else False),  # all give counts; two values give no value (False)
}


def fresh(question, item):
    """One blind check: a fresh `claude -p` that sees the question and the item, nothing else."""
    import subprocess
    prompt = f"{question}\n\nThe item:\n{json.dumps(item, indent=1, default=str)}"
    return subprocess.run(["claude", "-p", prompt], capture_output=True, text=True, stdin=subprocess.DEVNULL,
                          timeout=600, check=True).stdout


def ask_one(check, question, item):
    """The check's answer, or None when it is down: it failed, timed out or said nothing."""
    try:
        answer = check(question, item)
    except Exception:
        return None
    return None if answer is None or str(answer).strip() == "" else answer


def agree(question, item, checks=2, settle="both", agent=None, record=None):
    """The verdict of `checks` blind checks on one item, settled by a rule in RULES; None when a check is down (the item
    waits for the next run). `checks`: a number of fresh `claude -p` checks, or the checks themselves, each a function
    (question, item) -> answer that never sees another's. `record` gets one row per item, the split marked, under
    `agent`'s name; record_sql turns them into the insert that keeps them."""
    if settle not in RULES:
        raise ValueError(f"no settle rule {settle!r}: add it to two_checks.RULES")
    read, settled = RULES[settle]
    checks = [fresh] * checks if isinstance(checks, int) else checks
    said = [ask_one(c, question, item) for c in checks]
    answers = [x for x in (read(a) for a in said if a is not None) if x is not None]
    down = len(said) - len(answers)
    verdict = None if down else settled(answers)
    if record:
        record({"agent": agent, "item": str(item["id"] if isinstance(item, dict) else item), "settle": settle,
                "answers": answers, "down": down, "verdict": verdict, "split": len(set(answers)) > 1})
    return verdict


def told(*answers):
    """Checks that already answered (each helper's line in its own file, written alone): agree's `checks` for them."""
    return [lambda q, i, a=a: a for a in answers]


def lit(v):
    """A text literal. A -- is split ('a -'||'- b'): Composio's SQL tool reads one inside a value as a comment."""
    return "'" + re.sub(r"-(?=-)", "-'||'", str(v).replace("'", "''")) + "'"


def as_json(v):
    """A verdict or the answers as JSON: a set (the `same` rule's days and starts) as a sorted list, a date as its text."""
    return json.dumps(v, default=lambda x: sorted(x, key=str) if isinstance(x, (set, frozenset)) else str(x))


def record_sql(rows):
    """`record`'s rows as one insert into private.two_check_splits, for a caller's migration; '' when there are none."""
    if not rows:
        return ""
    if not all(r["agent"] for r in rows):
        raise ValueError("a split row needs its agent: pass agent= to agree")
    values = ",\n  ".join(
        f"({lit(r['agent'])}, {lit(r['item'])}, {lit(r['settle'])}, {lit(as_json(r['answers']))}::jsonb, "
        f"{int(r['down'])}, {'null' if r['verdict'] is None else lit(as_json(r['verdict']))}, "
        f"{'true' if r['split'] else 'false'})" for r in rows)
    return ("insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values\n  "
            + values + ";")


def record_rest(db, rows):
    """`record`'s rows sent to private.two_check_splits through public.record_two_check_splits, for a step that writes
    through REST (the cloud morning: db.py's Db); nothing when there are none. A step's split rows are kept, never read."""
    if not rows:
        return
    if not all(r["agent"] for r in rows):
        raise ValueError("a split row needs its agent: pass agent= to agree")
    as_value = lambda v: json.loads(as_json(v))  # noqa: E731  (a set as a list, a date as its text)
    try:  # a record that fails never stops the step: what went live has gone live
        db.rest("POST", "rpc/record_two_check_splits",
                {"p_rows": [{**r, "answers": as_value(r["answers"]), "verdict": as_value(r["verdict"])} for r in rows]})
    except Exception as e:
        print(f"[two-checks] {len(rows)} split rows not kept: {' '.join(str(e).split())[:200]}")


def selftest():
    passed = 0

    def check(ok, what):
        nonlocal passed
        assert ok, what
        passed += 1

    said = lambda word: lambda q, i: word
    check(agree("Is it a story?", {"id": "1"}, [said("agree"), said("Yes.")]) is True, "both agree: yes")
    check(agree("Is it a story?", {"id": "1"}, [said("agree"), said("disagree\nit is a sale")]) is False, "a disagree: no")
    check(agree("Is it a story?", {"id": "1"}, [said("agree"), said("I think so, mostly")]) is False,
          "a reply that is neither word counts as disagree")
    check(agree("Is it a story?", {"id": "1"}, [said(True), said("**Agree**")]) is True, "True and a bolded word read as yes")
    check(agree("Who is it for?", "e", told("Kids", " Kids"), settle="same") == "Kids"
          and agree("Who is it for?", "e", told("Kids", "Teens"), settle="same") is False,
          "told: answers the helpers already wrote, settled the same way")

    def down(q, i):
        raise TimeoutError("no answer in 10 minutes")
    rows = []
    for checks in ([said("agree"), down], [said("agree"), said(None)], [said("agree"), said("  ")]):
        check(agree("Is it a story?", {"id": "1"}, checks, record=rows.append) is None, "a check down: no verdict, it waits")
    check([r["down"] for r in rows] == [1, 1, 1] and not any(r["split"] for r in rows), "a check down is not a split")
    rows = []
    agree("Is it a story?", {"id": "7"}, [said("agree"), said("no")], agent="community-stories", record=rows.append)
    agree("Is it a story?", "8", [said("no"), said("no")], agent="community-stories", record=rows.append)
    check(rows == [{"agent": "community-stories", "item": "7", "settle": "both", "answers": [True, False], "down": 0,
                    "verdict": False, "split": True},
                   {"agent": "community-stories", "item": "8", "settle": "both", "answers": [False, False], "down": 0,
                    "verdict": False, "split": False}], rows)

    rows = []
    level = "How important is it, 1 to 5?"
    check(agree(level, "9", [said(4), said("2\nonly its followers")], settle="lower", record=rows.append) == 2,
          "lower: the lower level counts")
    check(agree(level, "9", [said("5"), said(5)], settle="lower") == 5, "lower: a 5 needs both")
    check(rows[0]["answers"] == [4, 2] and rows[0]["split"], rows)
    check(agree(level, "9", [said(4), said("very")], settle="lower") is None, "lower: a reply with no level waits")
    same = []
    url = "What is its sign-up page?"
    check(agree(url, "a", [said("https://x.org/s"), said("https://x.org/s")], settle="same", record=same.append)
          == "https://x.org/s", "same: both give one value, the value counts")
    check(agree(url, "a", [said("fall"), said("spring")], settle="same", record=same.append) is False,
          "same: two values, no value")
    check(agree(url, "a", [said("fall"), said("")], settle="same") is None, "same: a check that found nothing waits")
    check([r["split"] for r in same] == [False, True], same)
    try:
        agree(level, "9", [said(4), said(4)], settle="mean")
        check(False, "an unknown rule must be refused")
    except ValueError:
        check(True, "")

    check(record_sql([]) == "", "no rows, no SQL")
    sql = record_sql([{"agent": "community-stories", "item": "o'brien--1", "settle": "both", "answers": [True, False],
                       "down": 0, "verdict": False, "split": True},
                      {"agent": "news", "item": "9", "settle": "lower", "answers": [4], "down": 1, "verdict": None,
                       "split": False}])
    check(sql == "insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values\n"
                 "  ('community-stories', 'o''brien-'||'-1', 'both', '[true, false]'::jsonb, 0, 'false', true),\n"
                 "  ('news', '9', 'lower', '[4]'::jsonb, 1, null, false);", sql)
    check(record_sql([{**rows[0], "agent": "news"}]).endswith("'[4, 2]'::jsonb, 0, '2', true);"), "a level verdict as text")
    from datetime import date as d_, time as t_
    shows = []  # event_parts' time fixes: each helper's (day, start) set, settled by `same`
    agree("Which day and start?", "e1", [said(frozenset({(d_(2026, 12, 7), t_(13, 30))}))] * 2, settle="same",
          agent="event-parts", record=shows.append)
    check(record_sql(shows).endswith("'event-parts', 'e1', 'same', '[[[\"2026-12-07\", \"13:30:00\"]], "
                                     "[[\"2026-12-07\", \"13:30:00\"]]]'::jsonb, 0, '[[\"2026-12-07\", \"13:30:00\"]]', false);"),
          f"a set of days and starts as a JSON list: {record_sql(shows)}")
    class Rest:
        calls = []

        def rest(self, method, path, body=None, prefer=None):
            self.calls.append((method, path, body))
            return 1
    sent = Rest()
    record_rest(sent, shows)
    record_rest(sent, [])
    check(sent.calls == [("POST", "rpc/record_two_check_splits", {"p_rows": [
        {"agent": "event-parts", "item": "e1", "settle": "same", "answers": [[["2026-12-07", "13:30:00"]]] * 2, "down": 0,
         "verdict": [["2026-12-07", "13:30:00"]], "split": False}]})],
          f"the morning's rows through the one function, as JSON; none sends nothing: {sent.calls}")

    class Shut:
        def rest(self, *a, **k):
            raise RuntimeError("404 no function")
    record_rest(Shut(), shows)
    check(True, "a record that fails doesn't stop the step")
    try:
        record_sql([{**rows[0], "agent": None}])
        check(False, "a row with no agent must be refused")
    except ValueError:
        check(True, "")

    import os, tempfile
    from pathlib import Path
    with tempfile.TemporaryDirectory() as tmp:  # checks=2: two fresh `claude -p`, here a fake one that logs its prompt
        fake = Path(tmp) / "claude"
        fake.write_text(f'#!/bin/sh\nprintf "%s\\n---\\n" "$2" >> "{tmp}/asked"\necho agree\n')
        fake.chmod(0o755)
        path, os.environ["PATH"] = os.environ["PATH"], f"{tmp}:{os.environ['PATH']}"
        try:
            got = agree("Does this fix stop them coming back? Answer agree or disagree on the first line.", {"id": "x", "fix": "f"})
        finally:
            os.environ["PATH"] = path
        asked = (Path(tmp) / "asked").read_text().split("\n---\n")[:-1]
        check(got is True and len(asked) == 2 and asked[0] == asked[1], "checks=2 asks two fresh checks the same thing")
        check('"fix": "f"' in asked[0] and asked[0].startswith("Does this fix"), "each sees only the question and the item")
    print(f"two_checks.py selftest: {passed} passed")


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        selftest()
    else:
        sys.exit(__doc__)
