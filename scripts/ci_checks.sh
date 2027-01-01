#!/bin/bash
#
# The checks GitHub's quick jobs run (.github/workflows/ci.yml calls this script), so the same
# checks can run on this Mac before a push: scripts/push_main.py runs, for every push to main, each
# one whose files changed since it last passed (its READS).
# Twice on 2026-10-16 a push went red because only the one changed script had been run (BP app
# retro, 2026-10-17).
#
#   bash scripts/ci_checks.sh                 all four
#   bash scripts/ci_checks.sh rules db        instruction files, database stories
#   bash scripts/ci_checks.sh registry        the registry's validator and the morning job's self-tests
#   bash scripts/ci_checks.sh functions       deno check on every supabase/functions/*/index.ts
#
# BP_CI_NODE_MODULES: a node_modules folder to use for the database stories instead of
# installing one (push_main.py keeps one cached).
set -euo pipefail
cd "$(dirname "$0")/.."

# functions runs second: it takes seconds, so a type error stops a push before the slow database stories.
for part in ${*:-rules functions db registry}; do
    echo "== $part"
    case "$part" in
        rules)
            python3 scripts/bp_rules.py check
            (cd scripts && python3 -m unittest -q test_bp_rules test_apply_migration test_ci_scope test_push_main)
            ;;
        db)
            (
                cd supabase/tests
                if [ -d "${BP_CI_NODE_MODULES:-/nonexistent}" ] && [ ! -e node_modules ]; then
                    ln -s "$BP_CI_NODE_MODULES" node_modules
                fi
                [ -d node_modules ] || npm install --no-audit --no-fund
                sh run.sh --self-check
                npm test
            )
            ;;
        registry)
            # A library GitHub doesn't have fails there and not here: each must be in ci-packages.txt.
            python3 - <<'EOF'
import ast, pathlib, sys
here = pathlib.Path("sources/scripts")
listed = {line.split()[0] for line in (here / "ci-packages.txt").read_text().splitlines()
          if line.strip() and not line.startswith("#")}
known = listed | {p.stem for p in here.glob("*.py")} | set(sys.stdlib_module_names)
missing = []
for p in sorted(here.glob("*.py")):
    for node in ast.walk(ast.parse(p.read_text())):
        if isinstance(node, ast.Import):
            names = [a.name for a in node.names]
        elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
            names = [node.module]
        else:
            continue
        missing += [f"{p}:{node.lineno} imports {n}" for n in names if n.split(".")[0] not in known]
if missing:
    sys.exit("Add each to sources/scripts/ci-packages.txt with its Ubuntu package and pip name "
             "(GitHub's runner lacks it):\n  " + "\n  ".join(missing))
EOF
            # The cloud routines' python3 is 3.11: a script only a newer Python parses stops every
            # routine at its first command (Oct 29's social watch). ready.py checks the same there.
            py311=${BP_PY311:-$(command -v python3.11 || uv python find 3.11 2>/dev/null || true)}
            [ -n "$py311" ] || { echo "ci_checks.sh: no Python 3.11 to parse the scripts with (uv python install 3.11)" >&2; exit 1; }
            "$py311" -c 'import sys; [compile(open(f).read(), f, "exec") for f in sys.argv[1:]]' sources/scripts/*.py
            sh sources/validate
            python3 sources/scripts/test_census.py
            # Side by side (GitHub's runner has 4 cores), each one's output kept and printed in this order
            # after, and the failed ones named last (BP app faster-ships 01). morning's takes about 2 minutes alone.
            selftests=(accounts apple_maps audience gone_places batch card_tags importance importance_moves main_source check_flags check_judge check_outlets check_repeats check_same_event composio event_parts event_photos feed_judge find_calendars find_spots learned live_news meeting_times morning morning_run game_watch promise_check nothing_scheduled place_photos place_rows read_events ready run signups social spots story_summaries team_logos check_team_logos game_photos team_seasons towns venue_spots where clean_logo logo logo_check place_logos share_cards tournaments two_checks verify write_judged writer_wins)
            log=$(mktemp -d)
            printf '%s\n' "${selftests[@]}" | xargs -P 8 -I{} sh -c \
                'python3 "sources/scripts/$1.py" --selftest >"$2/$1" 2>&1 || touch "$2/$1.failed"' _ {} "$log"
            for s in "${selftests[@]}"; do echo "== $s --selftest"; cat "$log/$s"; done
            failed=$(cd "$log" && ls -- *.failed 2>/dev/null | sed 's/\.failed$//' | paste -sd' ' - || true)
            rm -rf "$log"
            [ -z "$failed" ] || { echo "ci_checks.sh: self-test failed: $failed" >&2; exit 1; }
            ;;
        functions)
            # Every edge function, type-checked by the Deno that Supabase runs them on: a new folder
            # is checked with no edit here. Node's type stripping checks nothing (BP app
            # agent-guardrails 16). DENO_NO_PACKAGE_JSON: a package.json above the repo (this Mac's
            # home folder has one) makes deno look for npm: packages in a node_modules that isn't there.
            command -v deno >/dev/null || { echo "ci_checks.sh: no deno to check the edge functions with (brew install deno)" >&2; exit 1; }
            fns=(supabase/functions/*/index.ts)
            DENO_NO_PACKAGE_JSON=1 NO_COLOR=1 deno check --quiet --no-lock "${fns[@]}"
            fns=("${fns[@]#supabase/functions/}")
            echo "type-checked ${#fns[@]} edge functions: ${fns[*]%/index.ts}"
            ;;
        *)
            echo "ci_checks.sh: no check named '$part' (rules, db, registry, functions)" >&2
            exit 2
            ;;
    esac
done
