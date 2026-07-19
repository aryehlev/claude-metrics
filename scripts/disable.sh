#!/usr/bin/env bash
# Remove telemetry env vars from ~/.claude/settings.json and stop the stack.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib.sh"

load_config

SETTINGS="$HOME/.claude/settings.json"
TELEMETRY_KEYS='["CLAUDE_CODE_ENABLE_TELEMETRY","OTEL_METRICS_EXPORTER","OTEL_LOGS_EXPORTER","OTEL_EXPORTER_OTLP_PROTOCOL","OTEL_EXPORTER_OTLP_METRICS_ENDPOINT","OTEL_EXPORTER_OTLP_LOGS_ENDPOINT","CLAUDE_CODE_ENHANCED_TELEMETRY_BETA","OTEL_TRACES_EXPORTER","OTEL_EXPORTER_OTLP_TRACES_ENDPOINT","OTEL_METRIC_EXPORT_INTERVAL","OTEL_LOGS_EXPORT_INTERVAL","OTEL_TRACES_EXPORT_INTERVAL"]'

if [ -f "$SETTINGS" ]; then
  BACKUP="$SETTINGS.claude-metrics-backup.$(date +%Y%m%d%H%M%S)"
  cp "$SETTINGS" "$BACKUP"
  if [ ! -x "$JQ" ]; then
    echo "ERROR: bundled jq not found at $JQ — run /claude-metrics:setup first" >&2
    exit 1
  fi
  "$JQ" --argjson keys "$TELEMETRY_KEYS" \
    '.env = ((.env // {}) | with_entries(select(.key as $k | $keys | index($k) | not))) | if .env == {} then del(.env) else . end' \
    "$SETTINGS" >"$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS"
  echo "==> telemetry env removed from $SETTINGS (backup: $BACKUP)"
else
  echo "==> $SETTINGS not found, nothing to remove"
fi

"$SCRIPT_DIR/stop.sh"
echo ""
echo "Telemetry disabled (takes effect in new Claude Code sessions)."
echo "Collected data kept under $CM_HOME/data — delete $CM_HOME to remove everything."
