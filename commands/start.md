---
description: Start the local metrics stack (VictoriaMetrics, VictoriaLogs, VictoriaTraces, Grafana)
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}"/scripts/*)
---

Start the local metrics stack by running with the Bash tool:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/start.sh"
```

Report which components started (or were already running) and their health status. If setup has never been run, tell the user to run `/claude-metrics:setup` first.
