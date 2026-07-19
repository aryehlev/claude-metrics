# claude-metrics

Local, Docker-free observability for [Claude Code](https://code.claude.com): see your token usage, cost, sessions, lines of code, tool activity, and per-turn traces in Grafana — all stored on your own machine.

```
Claude Code ──OTLP──► VictoriaMetrics :8428   (metrics)
            ├─OTLP──► VictoriaLogs   :9428   (events)
            └─OTLP──► VictoriaTraces :10428  (traces, beta)
                          ▲
Grafana :3000 ────────────┘  (pre-provisioned dashboards + trace explorer)
```

Everything runs as plain native binaries (macOS and Linux, Intel and ARM). No Docker, no cloud, no accounts. Data never leaves `~/.claude-metrics/`.

## Install

In any Claude Code session:

```
/plugin marketplace add aryehlev/claude-metrics
/plugin install claude-metrics@claude-metrics
```

Then run:

```
/claude-metrics:setup
```

This downloads VictoriaMetrics, VictoriaLogs, VictoriaTraces, and Grafana (~200 MB, one time) into `~/.claude-metrics/`, starts them, and writes the telemetry settings into `~/.claude/settings.json` (with a timestamped backup). **Restart your Claude Code session** afterwards — telemetry only flows from sessions started after setup.

Open the dashboards with `/claude-metrics:dashboard` or at <http://127.0.0.1:3000> (no login).

Zero runtime dependencies: everything — the databases, Grafana, even the `jq` used to edit `~/.claude/settings.json` — is a downloaded native binary. Only `curl` and `tar` (present on every macOS/Linux) are needed to install.

## Commands

| Command | What it does |
|---|---|
| `/claude-metrics:setup` | Download, configure, enable telemetry, start everything (idempotent) |
| `/claude-metrics:start` | Start the stack |
| `/claude-metrics:stop` | Stop the stack |
| `/claude-metrics:status` | Health check + "is data arriving?" |
| `/claude-metrics:dashboard` | Open Grafana in the browser |
| `/claude-metrics:disable` | Remove telemetry settings and stop the stack |

A `SessionStart` hook restarts the stack automatically (e.g. after a reboot) once setup has been run — you never have to think about it.

## Dashboards

Provisioned under the *Claude Code* folder in Grafana:

- **Overview** — cost, tokens, sessions, active time, lines of code; tokens by type (input / output / cache) and by model; cost over time.
- **Usage detail** — lines added vs removed, commits and PRs, cost by model, cache-efficiency token share, permission decisions, active time per day.
- **Events** — live event log from VictoriaLogs: tool results, permission decisions, API requests and errors.

### Traces (beta)

Claude Code's distributed tracing (`CLAUDE_CODE_ENHANCED_TELEMETRY_BETA`) is enabled and stored in VictoriaTraces. Explore traces in Grafana: **Explore → VictoriaTraces datasource** — each agent turn is a `claude_code.interaction` span with nested LLM requests, tool executions, and permission-prompt waits, so you can see exactly where a turn spent its time. (Beta: span shape may change between Claude Code releases.)

## Privacy

- Everything is bound to `127.0.0.1` — nothing is reachable from the network.
- All data stays in `~/.claude-metrics/data/` (metrics kept 180 days, events 90 days by default).
- **Prompt text is not collected.** Claude Code redacts prompt content from telemetry unless you explicitly opt in (`OTEL_LOG_USER_PROMPTS=1`), which this plugin does not do.
- `/claude-metrics:disable` turns exporting off; delete `~/.claude-metrics/` to remove all collected data.

## Configuration

Ports, versions, and retention live in `~/.claude-metrics/config.env` (created on first setup):

```sh
VM_PORT=8428
VL_PORT=9428
VT_PORT=10428
UI_PORT=3000
VM_RETENTION=180d
VL_RETENTION=90d
VT_RETENTION=30d
```

Edit, then re-run `/claude-metrics:setup` to re-render configs and restart.

## How it works

Claude Code has [built-in OpenTelemetry support](https://code.claude.com/docs/en/monitoring-usage). This plugin sets the standard OTel env vars in your user `~/.claude/settings.json`:

```json
{
  "env": {
    "CLAUDE_CODE_ENABLE_TELEMETRY": "1",
    "OTEL_METRICS_EXPORTER": "otlp",
    "OTEL_LOGS_EXPORTER": "otlp",
    "OTEL_EXPORTER_OTLP_PROTOCOL": "http/protobuf",
    "OTEL_EXPORTER_OTLP_METRICS_ENDPOINT": "http://127.0.0.1:8428/opentelemetry/v1/metrics",
    "OTEL_EXPORTER_OTLP_LOGS_ENDPOINT": "http://127.0.0.1:9428/insert/opentelemetry/v1/logs",
    "CLAUDE_CODE_ENHANCED_TELEMETRY_BETA": "1",
    "OTEL_TRACES_EXPORTER": "otlp",
    "OTEL_EXPORTER_OTLP_TRACES_ENDPOINT": "http://127.0.0.1:10428/insert/opentelemetry/v1/traces"
  }
}
```

VictoriaMetrics ingests OTLP directly (no collector needed) and runs with `-usePromCompatibleNaming`, so metrics are queryable as `claude_code_token_usage`, `claude_code_cost_usage`, etc. VictoriaLogs ingests the OTel log events; VictoriaTraces ingests trace spans and exposes a Jaeger-compatible query API. VictoriaTraces exposes a Jaeger-compatible query API, so Grafana's built-in Jaeger datasource reads it with no extra plugin. Grafana runs from the standalone tarball (still just a native binary — no Docker) with all three datasources and the dashboards provisioned automatically.

One subtlety baked into the dashboards: Claude Code's counters are **per-session series** that reset at session start, and short runs may export a single sample — plain `increase()` misses those entirely. The dashboards use MetricsQL's `increase_pure()`, which counts a series' birth value, so totals match reality exactly.

## Uninstall

```
/claude-metrics:disable        # remove telemetry settings, stop the stack
/plugin uninstall claude-metrics@claude-metrics
rm -rf ~/.claude-metrics       # delete binaries + collected data
```
