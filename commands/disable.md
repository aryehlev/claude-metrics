---
description: Disable Claude Code telemetry export and stop the metrics stack
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}"/scripts/*)
---

Disable telemetry and stop the stack by running with the Bash tool:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/disable.sh"
```

Report to the user:
- The telemetry env vars were removed from `~/.claude/settings.json` (a timestamped backup was made) — takes effect in new sessions.
- The stack was stopped. Collected data is kept under `~/.claude-metrics/data/`; they can delete that directory (or all of `~/.claude-metrics/`) to remove it, and re-run `/claude-metrics:setup` to re-enable everything later.
