#!/usr/bin/env bash
# Start VictoriaMetrics, VictoriaLogs, and Grafana as background daemons.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib.sh"

load_config

if [ ! -x "$CM_HOME/bin/victoria-metrics" ] || [ ! -x "$CM_HOME/grafana/bin/grafana" ]; then
  echo "ERROR: stack not installed — run /claude-metrics:setup first" >&2
  exit 1
fi

start_daemon "victoria-metrics" "$CM_HOME/run/vm.pid" "$CM_HOME/logs/vm.log" \
  "$CM_HOME/bin/victoria-metrics" \
  -storageDataPath="$CM_HOME/data/vm" \
  -retentionPeriod="$VM_RETENTION" \
  -usePromCompatibleNaming \
  -httpListenAddr="127.0.0.1:$VM_PORT"

start_daemon "victoria-logs" "$CM_HOME/run/vl.pid" "$CM_HOME/logs/vl.log" \
  "$CM_HOME/bin/victoria-logs" \
  -storageDataPath="$CM_HOME/data/vl" \
  -retentionPeriod="$VL_RETENTION" \
  -httpListenAddr="127.0.0.1:$VL_PORT"

start_daemon "victoria-traces" "$CM_HOME/run/vt.pid" "$CM_HOME/logs/vt.log" \
  "$CM_HOME/bin/victoria-traces" \
  -storageDataPath="$CM_HOME/data/vt" \
  -retentionPeriod="$VT_RETENTION" \
  -httpListenAddr="127.0.0.1:$VT_PORT"

start_daemon "grafana" "$CM_HOME/run/grafana.pid" "$CM_HOME/logs/grafana.log" \
  "$CM_HOME/grafana/bin/grafana" server \
  --homepath "$CM_HOME/grafana" \
  --config "$CM_HOME/grafana-conf/grafana.ini"

wait_healthy "victoria-metrics" "$VM_PORT" "/health" 15
wait_healthy "victoria-logs" "$VL_PORT" "/health" 15
wait_healthy "victoria-traces" "$VT_PORT" "/health" 15
wait_healthy "grafana" "$UI_PORT" "/api/health" 30
