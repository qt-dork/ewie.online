#!/usr/bin/env sh

set -eu
cd "$(dirname "$0")/.."
LUME_DIR="${LUME_DIR:-$(cd .. && pwd)/frontend}"
export LUME_SITE="$LUME_DIR/_site"
database="${TMPDIR:-/tmp}/ewie-preview.sqlite"

# (cd "$LUME_DIR" && pnpm run build && git checkout -q _stable-urls.json)
(cd "$LUME_DIR" && pnpm run build)
rm -f "$database" "$database"-*

caddy run --config dev/Caddyfile --adapter caddyfile &
caddy_pid=$!
trap 'kill $caddy_pid 2>/dev/null' EXIT

EWIE_POSTS_URL=${LUME_SITE}/posts.json \
  gleam run &
server_pid=$!
trap 'kill $caddy_pid $server_pid 2>/dev/null' EXIT

echo "Preview ready at http://127.0.0.1:3000"
wait $server_pid
