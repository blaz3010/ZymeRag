#!/bin/sh
# Make sure writable dirs (named volumes / bind mounts) belong to appuser,
# then drop root privileges and run the real command.
set -e

if [ "$(id -u)" = "0" ]; then
    for d in /app/Data /app/.cache/huggingface /app/.cache/crawl4ai; do
        mkdir -p "$d"
        # only recurse when the top-level owner is wrong (keeps restarts fast)
        if [ "$(stat -c %u "$d")" != "1000" ]; then
            chown -R 1000:1000 "$d" || echo "warning: could not chown $d"
        fi
    done
    # crawl4ai creates $CRAWL4_AI_BASE_DIRECTORY/.crawl4ai at import time
    mkdir -p "$CRAWL4_AI_BASE_DIRECTORY/.crawl4ai"
    chown -R 1000:1000 "$CRAWL4_AI_BASE_DIRECTORY"
    exec setpriv --reuid=1000 --regid=1000 --init-groups "$@"
fi

exec "$@"