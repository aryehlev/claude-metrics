#!/usr/bin/env bash
# Stop all claude-metrics daemons.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/lib.sh"

load_config

stop_daemon "grafana" "$CM_HOME/run/grafana.pid"
stop_daemon "victoria-traces" "$CM_HOME/run/vt.pid"
stop_daemon "victoria-logs" "$CM_HOME/run/vl.pid"
stop_daemon "victoria-metrics" "$CM_HOME/run/vm.pid"
