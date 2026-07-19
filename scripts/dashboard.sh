#!/usr/bin/env bash
# Open Grafana in the default browser.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib.sh"

load_config

if ! port_alive "$UI_PORT" "/api/health"; then
  echo "Grafana is not running — start it with /claude-metrics:start"
  exit 1
fi

URL="http://127.0.0.1:$UI_PORT"
if command -v open >/dev/null 2>&1; then
  open "$URL"
elif command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$URL"
else
  echo "Open $URL in your browser."
  exit 0
fi
echo "Opened $URL"
