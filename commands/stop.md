---
description: Stop the local metrics stack
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}"/scripts/*)
---

Stop the local metrics stack by running with the Bash tool:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/stop.sh"
```

Report which components were stopped. Note to the user that Claude Code sessions will still try to export telemetry (harmlessly failing) until they run `/claude-metrics:disable`.
