#!/usr/bin/env python3
"""
check_logos.py: do two helpers with sources/models/logo-check.md leave every right logo alone and catch the wrong ones?
The morning takes a place's logo off on their word with no person looking first (logo_check.py), so the bar's first half
is the hard one: no right logo called wrong by both, in any run.

sources/evals/logo-check/logos.json: 90 live logos of the 526 looked at one by one on 2026-12-26 (BP app logo-cutouts
10), 28 of those same logos put beside another's name, the two real wrong ones Jesse was shown, and 16 good ones with a
part sliced off (`crop`, made here). `hard` marks 7 wrong ones nothing gives away (no words on the logo, and no nickname
on the team's row, or a letter that fits): they are printed and not counted, as no picture can tell them.
Each reading goes through Claude Code on Jesse's plan, 6 logos to a sheet, as a morning's.

The bar, in each run: 0 right logos called wrong; at least 90% of the wrong ones called wrong. The cut ones are printed:
a missed one stays as it is.

  python3 sources/scripts/check_logos.py [--model sonnet] [--runs 1]
"""

import argparse, io, json, random, sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import logo_check  # noqa: E402
from check_team_logos import ask  # noqa: E402

SOURCES = Path(__file__).resolve().parents[1]
CAUGHT = 0.9


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--model", default="sonnet", help="the morning's own model (default sonnet)")
    ap.add_argument("--runs", type=int, default=1, help="mornings, each of two readings (default 1)")
    ap.add_argument("--instructions", type=Path, default=SOURCES / "models" / "logo-check.md", help="a draft to try")
    a = ap.parse_args()
    from PIL import Image
    logos = json.loads((SOURCES / "evals" / "logo-check" / "logos.json").read_text())
    random.Random(9).shuffle(logos)
    folder = SOURCES.parent / ".runs" / "check-logos" / f"{datetime.now():%Y%m%d-%H%M%S}-{a.model}"
    folder.mkdir(parents=True)

    def get(key):
        url, crop = json.loads(key)
        data = logo_check.fetch(url)
        if crop:
            im = Image.open(io.BytesIO(data)).convert("RGBA")
            w, h = im.size
            out = io.BytesIO()
            im.crop((int(crop[0] * w), int(crop[1] * h), int(crop[2] * w), int(crop[3] * h))).save(out, "PNG")
            data = out.getvalue()
        return data
    laid, gone, unread = logo_check.lay_out([{**g, "url": json.dumps([g["url"], g.get("crop")])} for g in logos], folder, get)
    if gone or unread:
        sys.exit(f"{len(gone)} logos gone, {unread} not read: fix logos.json or try again")
    system, n = a.instructions.read_text(), -(-len(laid) // logo_check.PER_SHEET)

    def one(job):
        reading, sheet = job
        try:
            text = ask(a.model, system, (folder / f"batch-{sheet}.txt").read_text(), folder)
        except Exception as e:
            print(f"reading {reading} sheet {sheet}: {e}", flush=True)
            text = ""
        (folder / f"answer-{reading}-{sheet}.txt").write_text(text)
        return reading, logo_check.answers_in(text)
    with ThreadPoolExecutor(8) as pool:
        got = list(pool.map(one, [(r, s) for r in range(2 * a.runs) for s in range(1, n + 1)]))
    passed = True
    for morning in range(a.runs):
        said = [{k: v for r, part in got if r == 2 * morning + i for k, v in part.items()} for i in (0, 1)]
        both = {}
        for g in laid:
            words = [str((s.get(g["key"]) or {}).get("answer", "none")).lower() for s in said]
            both[g["key"]] = words[0] if words[0] == words[1] else "/".join(words)
        of = lambda want: [g for g in laid if g["want"] == want and not g.get("hard")]  # noqa: E731
        false = [g for g in of("ok") if both[g["key"]] == "wrong"]
        caught = [g for g in of("wrong") if both[g["key"]] == "wrong"]
        cut = [g for g in of("cut") if both[g["key"]] == "cut"]
        ok = not false and len(caught) >= CAUGHT * len(of("wrong"))
        passed &= ok
        print(f"morning {morning + 1}: {len(false)} of {len(of('ok'))} right logos called wrong; {len(caught)} of {len(of('wrong'))} "
              f"wrong ones caught; {len(cut)} of {len(of('cut'))} cut ones caught: {'pass' if ok else 'FAIL'}")
        for g in laid:
            if both[g["key"]] != g["want"]:
                print(f"  {g['want']} read {both[g['key']]}: {g['name']}{' (' + g['is'] + ')' if g.get('is') else ''}: "
                      + " | ".join((s.get(g["key"]) or {}).get("why", "") for s in said))
    print(f"{'PASS' if passed else 'FAIL'} ({folder})")
    sys.exit(0 if passed else 1)


if __name__ == "__main__":
    main()
