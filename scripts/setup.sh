#!/usr/bin/env bash
# Idempotent setup: download binaries, provision Grafana, enable Claude Code telemetry.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PLUGIN_ROOT="$(dirname "$SCRIPT_DIR")"
. "$SCRIPT_DIR/lib.sh"

load_config
detect_platform

echo "==> claude-metrics setup (platform: $OS/$ARCH, home: $CM_HOME)"
mkdir -p "$CM_HOME/bin" "$CM_HOME/data/vm" "$CM_HOME/data/vl" "$CM_HOME/data/vt" \
  "$CM_HOME/run" "$CM_HOME/logs" "$CM_HOME/ui"

if [ ! -f "$CM_CONFIG" ] || grep -q '^GRAFANA_' "$CM_CONFIG"; then
  cat >"$CM_CONFIG" <<EOF
VM_VERSION=$VM_VERSION
VL_VERSION=$VL_VERSION
VT_VERSION=$VT_VERSION
GRAFANA_VERSION=$GRAFANA_VERSION
JQ_VERSION=$JQ_VERSION
VM_PORT=$VM_PORT
VL_PORT=$VL_PORT
VT_PORT=$VT_PORT
UI_PORT=$UI_PORT
VM_RETENTION=$VM_RETENTION
VL_RETENTION=$VL_RETENTION
VT_RETENTION=$VT_RETENTION
EOF
  echo "==> wrote $CM_CONFIG"
elif ! grep -q '^VT_PORT=' "$CM_CONFIG"; then
  # migrate configs from before traces support
  cat >>"$CM_CONFIG" <<EOF
VT_VERSION=$VT_VERSION
VT_PORT=$VT_PORT
VT_RETENTION=$VT_RETENTION
EOF
  echo "==> added traces settings to $CM_CONFIG"
fi

# --- Migrate away from the custom dashboard UI (short-lived interim design) ---
if [ -d "$CM_HOME/ui" ] || [ -x "$CM_HOME/bin/static-web-server" ]; then
  if [ -f "$CM_HOME/run/ui.pid" ]; then
    kill "$(cat "$CM_HOME/run/ui.pid")" 2>/dev/null || true
    rm -f "$CM_HOME/run/ui.pid"
  fi
  rm -rf "$CM_HOME/ui" "$CM_HOME/bin/static-web-server"
  echo "==> removed custom dashboard UI (replaced by Grafana)"
fi

download_tarball() { # download_tarball <url> <dest_dir> <strip>
  tmp="$(mktemp)"
  echo "==> downloading $1"
  curl -fL --progress-bar -o "$tmp" "$1"
  tar -xzf "$tmp" -C "$2" --strip-components="${3:-0}"
  rm -f "$tmp"
}

# --- VictoriaMetrics ---
if [ -x "$CM_HOME/bin/victoria-metrics" ] && "$CM_HOME/bin/victoria-metrics" --version 2>/dev/null | grep -q "$VM_VERSION"; then
  echo "==> VictoriaMetrics $VM_VERSION already installed"
else
  download_tarball \
    "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/$VM_VERSION/victoria-metrics-$OS-$ARCH-$VM_VERSION.tar.gz" \
    "$CM_HOME/bin"
  mv -f "$CM_HOME/bin/victoria-metrics-prod" "$CM_HOME/bin/victoria-metrics"
  echo "==> installed VictoriaMetrics $VM_VERSION"
fi

# --- VictoriaLogs ---
if [ -x "$CM_HOME/bin/victoria-logs" ] && "$CM_HOME/bin/victoria-logs" --version 2>/dev/null | grep -q "$VL_VERSION"; then
  echo "==> VictoriaLogs $VL_VERSION already installed"
else
  download_tarball \
    "https://github.com/VictoriaMetrics/VictoriaLogs/releases/download/$VL_VERSION/victoria-logs-$OS-$ARCH-$VL_VERSION.tar.gz" \
    "$CM_HOME/bin"
  mv -f "$CM_HOME/bin/victoria-logs-prod" "$CM_HOME/bin/victoria-logs"
  echo "==> installed VictoriaLogs $VL_VERSION"
fi

# --- VictoriaTraces ---
if [ -x "$CM_HOME/bin/victoria-traces" ] && "$CM_HOME/bin/victoria-traces" --version 2>/dev/null | grep -q "$VT_VERSION"; then
  echo "==> VictoriaTraces $VT_VERSION already installed"
else
  download_tarball \
    "https://github.com/VictoriaMetrics/VictoriaTraces/releases/download/$VT_VERSION/victoria-traces-$OS-$ARCH-$VT_VERSION.tar.gz" \
    "$CM_HOME/bin"
  mv -f "$CM_HOME/bin/victoria-traces-prod" "$CM_HOME/bin/victoria-traces"
  echo "==> installed VictoriaTraces $VT_VERSION"
fi

# --- Grafana (standalone tarball — still just native binaries, no Docker) ---
GRAFANA_HOME="$CM_HOME/grafana"
if [ -x "$GRAFANA_HOME/bin/grafana" ] && [ -f "$GRAFANA_HOME/VERSION" ] && grep -q "^$GRAFANA_VERSION$" "$GRAFANA_HOME/VERSION"; then
  echo "==> Grafana $GRAFANA_VERSION already installed"
else
  rm -rf "$GRAFANA_HOME"
  mkdir -p "$GRAFANA_HOME"
  download_tarball "https://dl.grafana.com/oss/release/grafana-$GRAFANA_VERSION.$OS-$ARCH.tar.gz" "$GRAFANA_HOME" 1
  echo "==> installed Grafana $GRAFANA_VERSION"
fi

# --- Grafana logs datasource plugin (metrics + traces use built-in datasources) ---
if [ -d "$CM_HOME/data/grafana/plugins/victoriametrics-logs-datasource" ]; then
  echo "==> victoriametrics-logs-datasource plugin already installed"
else
  "$GRAFANA_HOME/bin/grafana" cli --homepath "$GRAFANA_HOME" \
    --pluginsDir "$CM_HOME/data/grafana/plugins" \
    plugins install victoriametrics-logs-datasource
  echo "==> installed Grafana plugin victoriametrics-logs-datasource"
fi

# --- jq (bundled so settings.json edits never depend on the system) ---
if [ -x "$JQ" ] && "$JQ" --version 2>/dev/null | grep -q "$JQ_VERSION"; then
  echo "==> jq $JQ_VERSION already installed"
else
  echo "==> downloading jq $JQ_VERSION"
  curl -fL --progress-bar -o "$JQ" \
    "https://github.com/jqlang/jq/releases/download/jq-$JQ_VERSION/jq-$JQ_OS-$ARCH"
  chmod +x "$JQ"
  echo "==> installed jq $JQ_VERSION"
fi

# --- Render Grafana config + provisioning (port/path substitution) ---
mkdir -p "$CM_HOME/grafana-conf/provisioning/datasources" \
  "$CM_HOME/grafana-conf/provisioning/dashboards" "$CM_HOME/dashboards" \
  "$CM_HOME/data/grafana/plugins"
render() { # render <src> <dest>
  sed -e "s/__VM_PORT__/$VM_PORT/g" -e "s/__VL_PORT__/$VL_PORT/g" \
    -e "s/__VT_PORT__/$VT_PORT/g" \
    -e "s/__UI_PORT__/$UI_PORT/g" -e "s|__CM_HOME__|$CM_HOME|g" "$1" >"$2"
}
render "$PLUGIN_ROOT/grafana/grafana.ini" "$CM_HOME/grafana-conf/grafana.ini"
render "$PLUGIN_ROOT/grafana/provisioning/datasources/victoria.yml" \
  "$CM_HOME/grafana-conf/provisioning/datasources/victoria.yml"
render "$PLUGIN_ROOT/grafana/provisioning/dashboards/default.yml" \
  "$CM_HOME/grafana-conf/provisioning/dashboards/default.yml"
cp -f "$PLUGIN_ROOT"/grafana/dashboards/*.json "$CM_HOME/dashboards/"
echo "==> rendered Grafana config and dashboards"

# --- Enable Claude Code telemetry in ~/.claude/settings.json ---
SETTINGS="$HOME/.claude/settings.json"
mkdir -p "$HOME/.claude"
[ -f "$SETTINGS" ] || echo '{}' >"$SETTINGS"
BACKUP="$SETTINGS.claude-metrics-backup.$(date +%Y%m%d%H%M%S)"
cp "$SETTINGS" "$BACKUP"

ENV_JSON=$(cat <<EOF
{
  "CLAUDE_CODE_ENABLE_TELEMETRY": "1",
  "OTEL_METRICS_EXPORTER": "otlp",
  "OTEL_LOGS_EXPORTER": "otlp",
  "OTEL_EXPORTER_OTLP_PROTOCOL": "http/protobuf",
  "OTEL_EXPORTER_OTLP_METRICS_ENDPOINT": "http://127.0.0.1:$VM_PORT/opentelemetry/v1/metrics",
  "OTEL_EXPORTER_OTLP_LOGS_ENDPOINT": "http://127.0.0.1:$VL_PORT/insert/opentelemetry/v1/logs",
  "CLAUDE_CODE_ENHANCED_TELEMETRY_BETA": "1",
  "OTEL_TRACES_EXPORTER": "otlp",
  "OTEL_EXPORTER_OTLP_TRACES_ENDPOINT": "http://127.0.0.1:$VT_PORT/insert/opentelemetry/v1/traces",
  "OTEL_METRIC_EXPORT_INTERVAL": "10000",
  "OTEL_LOGS_EXPORT_INTERVAL": "5000",
  "OTEL_TRACES_EXPORT_INTERVAL": "5000"
}
EOF
)

"$JQ" --argjson env "$ENV_JSON" '.env = (.env // {}) + $env' "$SETTINGS" >"$SETTINGS.tmp" \
  && mv "$SETTINGS.tmp" "$SETTINGS"
echo "==> telemetry env written to $SETTINGS (backup: $BACKUP)"

# --- (Re)start + health check — restart so Grafana re-reads provisioning ---
"$SCRIPT_DIR/stop.sh" >/dev/null
"$SCRIPT_DIR/start.sh"

echo ""
echo "Setup complete."
echo "  Grafana:         http://127.0.0.1:$UI_PORT"
echo "  VictoriaMetrics: http://127.0.0.1:$VM_PORT"
echo "  VictoriaLogs:    http://127.0.0.1:$VL_PORT"
echo "  VictoriaTraces:  http://127.0.0.1:$VT_PORT"
echo "NOTE: restart your Claude Code session so it picks up the telemetry settings."
