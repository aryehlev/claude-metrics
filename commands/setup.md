---
description: Download and configure the local metrics stack (VictoriaMetrics + VictoriaLogs + VictoriaTraces + Grafana) and enable Claude Code telemetry
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}"/scripts/*)
---

Set up the local Claude Code metrics stack.

1. Run with the Bash tool (this downloads ~200 MB of binaries on first run, so use a 10 minute timeout):

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh"
   ```

2. Report the outcome to the user:
   - Which components were installed/started and their health status.
   - That telemetry settings were written to `~/.claude/settings.json` (a timestamped backup was made).
   - **Important:** metrics only start flowing from NEW Claude Code sessions — the user must restart their session (or open a new one) for the telemetry env vars to take effect.
   - The Grafana URL: http://127.0.0.1:3000 (no login needed).

If the script fails, show the error output and suggest re-running `/claude-metrics:setup` (it is idempotent) or checking the logs under `~/.claude-metrics/logs/`.
