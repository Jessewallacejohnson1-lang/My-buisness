#!/usr/bin/env python3
"""two_checks.py: Two-checks, the one way an agent asks two blind checks the same question and settles their answers
(BP app agent-architecture C; Jesse, 2026-11-09: data goes live when two separate agent checks agree).

  from two_checks import agree
  agree(question, item, checks=2, settle="both", agent=None, record=None)  True, False, a level, or None (waits)
  python3 sources/scripts/two_checks.py --selftest

Rules: `both` (every check says agree or yes; a reply that is neither word counts as disagree) and `lower` (each answers
a level, the lowest counts). A check that fails or says nothing is down: no verdict. Another rule goes in RULES here.
"""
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
}


def fresh(question, item):
    """One blind check: a fresh `claude -p` that sees the question and the item, nothing else."""
    import json, subprocess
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
    `agent`'s name (where the rows are kept is Jesse's call, agent-architecture 10)."""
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
    try:
        agree(level, "9", [said(4), said(4)], settle="mean")
        check(False, "an unknown rule must be refused")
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
