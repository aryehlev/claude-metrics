#!/usr/bin/env bash
# Shared helpers for the claude-metrics plugin scripts.
set -euo pipefail

CM_HOME="${CLAUDE_METRICS_HOME:-$HOME/.claude-metrics}"
CM_CONFIG="$CM_HOME/config.env"

# Pinned defaults; overridable via config.env.
DEFAULT_VM_VERSION="v1.147.0"
DEFAULT_VL_VERSION="v1.52.0"
DEFAULT_VT_VERSION="v0.9.4"
DEFAULT_GRAFANA_VERSION="12.3.1"
DEFAULT_JQ_VERSION="1.8.2"
DEFAULT_VM_PORT=8428
DEFAULT_VL_PORT=9428
DEFAULT_VT_PORT=10428
DEFAULT_UI_PORT=3000
DEFAULT_VM_RETENTION="180d"
DEFAULT_VL_RETENTION="90d"
DEFAULT_VT_RETENTION="30d"

load_config() {
  # shellcheck disable=SC1090
  [ -f "$CM_CONFIG" ] && . "$CM_CONFIG"
  VM_VERSION="${VM_VERSION:-$DEFAULT_VM_VERSION}"
  VL_VERSION="${VL_VERSION:-$DEFAULT_VL_VERSION}"
  VT_VERSION="${VT_VERSION:-$DEFAULT_VT_VERSION}"
  GRAFANA_VERSION="${GRAFANA_VERSION:-$DEFAULT_GRAFANA_VERSION}"
  JQ_VERSION="${JQ_VERSION:-$DEFAULT_JQ_VERSION}"
  JQ="$CM_HOME/bin/jq"
  VM_PORT="${VM_PORT:-$DEFAULT_VM_PORT}"
  VL_PORT="${VL_PORT:-$DEFAULT_VL_PORT}"
  VT_PORT="${VT_PORT:-$DEFAULT_VT_PORT}"
  # GRAFANA_PORT honored for config.env files from pre-UI installs
  UI_PORT="${UI_PORT:-${GRAFANA_PORT:-$DEFAULT_UI_PORT}}"
  VM_RETENTION="${VM_RETENTION:-$DEFAULT_VM_RETENTION}"
  VL_RETENTION="${VL_RETENTION:-$DEFAULT_VL_RETENTION}"
  VT_RETENTION="${VT_RETENTION:-$DEFAULT_VT_RETENTION}"
}

detect_platform() {
  case "$(uname -s)" in
    Darwin) OS=darwin ;;
    Linux) OS=linux ;;
    *) echo "ERROR: unsupported OS: $(uname -s) (darwin/linux only)" >&2; exit 1 ;;
  esac
  case "$(uname -m)" in
    arm64|aarch64) ARCH=arm64 ;;
    x86_64|amd64) ARCH=amd64 ;;
    *) echo "ERROR: unsupported architecture: $(uname -m)" >&2; exit 1 ;;
  esac
  # jq release assets say "macos", not "darwin"
  case "$OS" in
    darwin) JQ_OS=macos ;;
    *) JQ_OS=linux ;;
  esac
}

port_alive() { # port_alive <port> <path> — 0 if an HTTP server answers
  curl -sf -o /dev/null --max-time 2 "http://127.0.0.1:$1$2"
}

pid_alive() { # pid_alive <pidfile>
  [ -f "$1" ] && kill -0 "$(cat "$1")" 2>/dev/null
}

# start_daemon <name> <pidfile> <logfile> <cmd...>
start_daemon() {
  name="$1" pidfile="$2" logfile="$3"; shift 3
  if pid_alive "$pidfile"; then
    echo "$name: already running (pid $(cat "$pidfile"))"
    return 0
  fi
  nohup "$@" >>"$logfile" 2>&1 &
  echo $! >"$pidfile"
  echo "$name: started (pid $!)"
}

stop_daemon() { # stop_daemon <name> <pidfile>
  name="$1" pidfile="$2"
  if pid_alive "$pidfile"; then
    kill "$(cat "$pidfile")" 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      pid_alive "$pidfile" || break
      sleep 0.5
    done
    if pid_alive "$pidfile"; then
      kill -9 "$(cat "$pidfile")" 2>/dev/null || true
    fi
    echo "$name: stopped"
  else
    echo "$name: not running"
  fi
  rm -f "$pidfile"
}

wait_healthy() { # wait_healthy <name> <port> <path> <seconds>
  name="$1" port="$2" path="$3" tries=$(( ${4:-15} * 2 ))
  i=0
  while [ "$i" -lt "$tries" ]; do
    if port_alive "$port" "$path"; then
      echo "$name: healthy on port $port"
      return 0
    fi
    sleep 0.5
    i=$((i + 1))
  done
  echo "ERROR: $name did not become healthy on port $port" >&2
  return 1
}
