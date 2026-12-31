#!/bin/sh
# `npm test`: every database story, one run at a time on this Mac. Each run uses every core and about 2 GB; three
# chats' at once (2026-12-31, noon) took the Mac to load 120 and 10 GB of swap. The next one waits here for its turn,
# whoever started it: npm test, scripts/ci_checks.sh db, push_main.py or apply_migration.py. The lock goes with the
# run, however it ends. GitHub's machines have no lockf and run one suite each. One file alone (node --test <file>)
# doesn't wait.
#
#   sh run.sh --self-check     two fake runs started together take turns
# BP_DB_LOCK and BP_DB_RUN are for the self-check.
LOCK=${BP_DB_LOCK:-/tmp/bp-db-tests.lock}
if [ "$1" = --self-check ]; then
    d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
    printf '#!/bin/sh\necho in >> "%s/log"; sleep 1; echo out >> "%s/log"; exit 3\n' "$d" "$d" > "$d/fake"; chmod +x "$d/fake"
    export BP_DB_LOCK="$d/lock" BP_DB_RUN="$d/fake"
    sh "$0" > /dev/null & a=$!; sh "$0" > /dev/null & b=$!
    wait $a; ra=$?; wait $b; rb=$?
    want="in out in out"; command -v lockf > /dev/null || want=$(paste -sd' ' "$d/log")
    [ "$(paste -sd' ' "$d/log")" = "$want" ] && [ "$ra$rb" = 33 ] && echo "run.sh: ok" && exit 0
    echo "run.sh: two runs overlapped, or an exit was lost ($(paste -sd' ' "$d/log"); $ra $rb)" >&2; exit 1
fi
set -- ${BP_DB_RUN:-node --test --test-global-setup=fixture.mjs} "$@"
command -v lockf > /dev/null || exec "$@"
lockf -k -s -t 0 "$LOCK" true || echo "Another chat's database stories are running: this run waits for its turn."
exec lockf -k "$LOCK" "$@"
