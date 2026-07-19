---
description: Open the Grafana dashboards in the browser
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}"/scripts/*)
---

Open Grafana by running with the Bash tool:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/dashboard.sh"
```

If it reports the stack is not running, offer to start it with `/claude-metrics:start`.
