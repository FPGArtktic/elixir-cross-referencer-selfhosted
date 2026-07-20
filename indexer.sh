#!/bin/sh
# Daily re-indexer for the Elixir Cross Referencer.
# Every day at 22:00 (container-local time - set the TZ env var to match your
# timezone) it refreshes every project that already has a built index.
# It intentionally does NOT run `index --all`, which would seed and download
# the whole Bootlin catalog.

run_index() {
    for d in /srv/elixir-data/*/; do
        # Only refresh projects that already have an index (non-empty data/).
        if [ -n "$(find "${d}data" -maxdepth 1 -type f 2>/dev/null | head -1)" ]; then
            echo "[indexer] $(date '+%F %T') indexing $(basename "$d")"
            index /srv/elixir-data "$(basename "$d")"
        fi
    done
}

while true; do
    now=$(date +%s)
    target=$(date -d 'today 21:42' +%s)
    [ "$target" -le "$now" ] && target=$(date -d 'tomorrow 21:42' +%s)
    echo "[indexer] sleeping until $(date -d "@$target" '+%F %T')"
    sleep "$((target - now))"
    run_index
done
