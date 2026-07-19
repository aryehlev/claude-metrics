#!/usr/bin/env bash
# Report stack health and whether Claude Code telemetry is arriving.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib.sh"

load_config

if [ ! -f "$CM_CONFIG" ]; then
  echo "claude-metrics: not set up — run /claude-metrics:setup"
  exit 0
fi

report() { # report <name> <pidfile> <port> <path>
  if pid_alive "$2" && port_alive "$3" "$4"; then
    echo "$1: running and healthy (port $3)"
  elif pid_alive "$2"; then
    echo "$1: process alive but NOT healthy (port $3)"
  else
    echo "$1: NOT running"
  fi
}

report "victoria-metrics" "$CM_HOME/run/vm.pid" "$VM_PORT" "/health"
report "victoria-logs" "$CM_HOME/run/vl.pid" "$VL_PORT" "/health"
report "victoria-traces" "$CM_HOME/run/vt.pid" "$VT_PORT" "/health"
report "grafana" "$CM_HOME/run/grafana.pid" "$UI_PORT" "/api/health"

echo ""
# Any claude_code metric received in the last 24h?
METRICS=$(curl -sf --max-time 5 \
  "http://127.0.0.1:$VM_PORT/api/v1/query" \
  --data-urlencode 'query=count(last_over_time(claude_code_token_usage[24h]))' 2>/dev/null || true)
if echo "$METRICS" | grep -q '"value"'; then
  echo "metrics: claude_code_token_usage received within the last 24h ✔"
else
  echo "metrics: no claude_code data in the last 24h (start a NEW Claude Code session after setup)"
fi

EVENTS=$(curl -sf --max-time 5 "http://127.0.0.1:$VL_PORT/select/logsql/query" \
  --data-urlencode 'query=_time:24h' --data-urlencode 'limit=1' 2>/dev/null || true)
if [ -n "$EVENTS" ]; then
  echo "events: log events received within the last 24h ✔"
else
  echo "events: no log events in the last 24h"
fi

TRACES=$(curl -sf --max-time 5 "http://127.0.0.1:$VT_PORT/select/jaeger/api/services" 2>/dev/null || true)
if echo "$TRACES" | grep -q 'claude' ; then
  echo "traces: claude-code traces received ✔"
else
  echo "traces: no traces yet (beta — requires a session started after setup)"
fi
