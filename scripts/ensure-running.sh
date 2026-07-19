#!/usr/bin/env bash
# SessionStart hook: silently make sure the stack is up. Fast no-op when
# not set up or already running. Never fails the session.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib.sh" 2>/dev/null || exit 0

load_config 2>/dev/null || exit 0
[ -f "$CM_CONFIG" ] || exit 0

if port_alive "$VM_PORT" "/health" && port_alive "$VL_PORT" "/health" \
  && port_alive "$VT_PORT" "/health" && port_alive "$UI_PORT" "/api/health"; then
  exit 0
fi

"$SCRIPT_DIR/start.sh" >>"$CM_HOME/logs/ensure-running.log" 2>&1 || true
exit 0
