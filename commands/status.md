---
description: Check health of the metrics stack and whether Claude Code data is arriving
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}"/scripts/*)
---

Check the metrics stack status by running with the Bash tool:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/status.sh"
```

Summarize for the user: which components are running/healthy, and whether Claude Code metrics and events have been received. If the stack is healthy but no data has arrived, remind them that telemetry only flows from sessions started AFTER `/claude-metrics:setup`, and that metrics are exported every ~10 seconds.
