#!/usr/bin/env python3
"""PreToolUse (Bash), cloud runs only: one step script to a call, its output read whole.

The routines (sources/models/morning.md, social.md, shows.md) say: every
`sources/scripts/*.py` command gets a Bash call of its own, never chained, and
long output goes to a file read whole, never through tail, head or cut. The
written rule alone did not hold: on Dec 15 the morning ran a heredoc write,
`judge-keep` and `finish` in one 6-minute call, and checked each of four
`finish` runs through `tail | cut` (BP app smooth-mornings 23). A chain of
long steps can pass the cloud's 10-minute limit and be moved to the
background (smooth-mornings 19).

So in a cloud session (CLAUDE_CODE_REMOTE=true) this refuses:
  - a command that names `sources/scripts/` and is not one plain
    `python3 sources/scripts/<x>.py <args>`, optionally after `cd <dir> &&`
    and before one `> file` / `> file 2>&1`;
  - `tail`, `head` or `cut` on anything under `.runs/`.
Local sessions are never touched. `python3 morning-guard.py selftest`.
"""
import json
import os
import re
import sys

ONE_STEP = re.compile(
    r"""^\s*(?:cd\s+[\w./~-]+\s*&&\s*)?
    python3\s+(?:[\w./~-]*/)?sources/scripts/[\w-]+\.py
    (?:\s+(?:'[^'\n]*'|"[^"\n$`]*"|[^\s;&|<>`$()'"\\]+))*
    (?:\s*>\s*[\w./~-]+(?:\s+2>&1)?)?\s*$""",
    re.X,
)
CUT = re.compile(r"(?:^|[\s|;&(])(?:tail|head|cut)\s")

CHAINED = ("Give each step script a Bash call of its own: just `python3 sources/scripts/<x>.py ...`, "
           "with at most `> file 2>&1` after it. Write helpers' lines to their file in one call, "
           "run the script in the next; never chain, pipe, loop or background a step "
           "(BP app smooth-mornings 19, 23).")
CUT_OUT = ("Read the whole file with the Read tool, never through tail, head or cut: a cut line "
           "is a line the report never sees (BP app smooth-mornings 20, 23).")


def verdict(cmd):
    """None to allow, else the reason to refuse."""
    if "sources/scripts/" in cmd and not ONE_STEP.match(cmd):
        return CHAINED
    if ".runs" in cmd and CUT.search(cmd):
        return CUT_OUT
    return None


def selftest():
    ok = [
        "python3 sources/scripts/ready.py morning",
        "python3 sources/scripts/morning.py finish > .runs/morning/finish.txt 2>&1",
        "python3 sources/scripts/event_parts.py keep --noon > .runs/morning/noon.txt 2>&1",
        "cd /home/user/My-buisness && python3 sources/scripts/event_photos.py judge-keep",
        "python3 /home/user/My-buisness/sources/scripts/social.py prepare busy",
        "python3 sources/scripts/place_photos.py takedown 42 \"Another shop's sign\"",
        "python3 sources/scripts/nothing_scheduled.py read 'https://x.org/a?b=1&c=2'",
        "ls .runs/morning/judge/look-*.txt",
        "cd /home/user/My-buisness/.runs/morning/judge && cat > looks.jsonl <<'E'\n{\"photo\": \"p4\"}\nE",
        "git log --oneline | head -5",
    ]
    refuse = [
        # Dec 15, 12:59:46: helpers' lines, judge-keep and finish in one call.
        "cat > verdicts.jsonl <<'E'\n{\"photo\": \"p1\"}\nE\ncd /home/user/My-buisness && "
        "python3 sources/scripts/event_photos.py judge-keep && "
        "python3 sources/scripts/morning.py finish > .runs/morning/finish.txt 2>&1",
        # Dec 15, 13:06 to 13:24, four times.
        "python3 sources/scripts/morning.py finish > .runs/morning/finish.txt 2>&1; "
        "wc -l .runs/morning/finish.txt; tail -n 1 .runs/morning/finish.txt | cut -c1-200",
        # Nov 24 and Nov 30 shapes.
        "python3 sources/scripts/ready.py social; python3 sources/scripts/social.py spend",
        "python3 sources/scripts/morning.py prepare 2>&1 | cut -c1-500 | tail -15",
        "for p in a b; do python3 sources/scripts/event_parts.py prepare $p; done",
        "python3 sources/scripts/morning.py prepare &",
        "python3 sources/scripts/x.py $(cat .runs/a.txt)",
        "python3 - <<'E'\nimport subprocess\nsubprocess.run(['python3','sources/scripts/event_photos.py','dig-keep'])\nE",
        "cut -c1-330 .runs/morning/today.txt",
        "tail -c 600 .runs/morning/finish.txt",
    ]
    bad = [c for c in ok if verdict(c)] + [c for c in refuse if not verdict(c)]
    for c in bad:
        print("wrong:", c.replace("\n", "\\n")[:120])
    print(f"{len(ok) + len(refuse) - len(bad)} passed, {len(bad)} failed")
    return 1 if bad else 0


def main():
    if sys.argv[1:] == ["selftest"]:
        sys.exit(selftest())
    if os.environ.get("CLAUDE_CODE_REMOTE") != "true":
        return
    try:
        cmd = json.load(sys.stdin).get("tool_input", {}).get("command") or ""
    except ValueError:
        return
    reason = verdict(cmd)
    if reason:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }}))


if __name__ == "__main__":
    main()
