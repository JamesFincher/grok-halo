# Grok-Halo 🔮🔄

**Autonomous AI build engine for Grok Build.** Ported from Devin-Halo. Grok-native.

Grok-Halo is a Ralph Loop system that takes a project from a PRD to deployed checkpoints — story by story, with typed evidence certificates, economic governance, parallel subagent verification, and no-progress detection. It runs on [Grok Build](https://x.ai) (CLI, headless, or API).

## Why Grok-Halo?

| Devin-Halo Problem | Grok-Halo Solution |
|-------------------|-------------------|
| Devin CLI required auth token | Grok Build: `curl -fsSL https://x.ai/cli/install.sh \| bash` — free, no OAuth |
| No native parallelism | Grok spawn: up to 8 parallel subagents with worktree isolation |
| No /goal mode | Grok /goal: built-in verification checklists |
| Cloud-locked | Grok runs locally, headless, or API — you own the infra |
| Proprietary format | Grok uses open Agent Skills spec (agentskills.io) |

## Quick Start

```bash
# 1. Install Grok Build
curl -fsSL https://x.ai/cli/install.sh | bash

# 2. Clone Grok-Halo
git clone https://github.com/JamesFincher/grok-halo.git
cd grok-halo

# 3. Setup (copies skills, creates .halo/, verifies install)
bash setup-grok-halo.sh

# 4. Initialize a project
grok halo-init                          # interactive
# OR headless:
grok -p "$(cat .grok/skills/halo-init/skill.md)"

# 5. Run the build loop
bash grok-halo-runner.sh

# 6. Single /goal cycle (cron-friendly)
grok goal "Run halo-build on $(pwd) — TDD, verify, deploy preview"
```

## Architecture

```
grok-halo/
├── AGENTS.md                    # Grok-native rules, denied ops, subagent mappings
├── HALO.md                      # Config (spend, cycles, denylist, model)
├── STATE.md                     # Story backlog, critique history, failure patterns
├── halo-budget.md               # Economic governance thresholds
├── HALO-FIRST-CYCLE.md          # First-run guide
├── README.md                    # This file
├── .gitignore
│
├── .grok/
│   ├── skills/                  # Grok-native skills (auto-discovered)
│   │   ├── halo-init/           # Deep study + grill + risk assessment
│   │   ├── halo-build/          # /goal build loop with subagent orchestration
│   │   ├── halo-verify/         # Parallel verifier subagent
│   │   ├── halo-triage/         # Daily health report
│   │   ├── halo-ci-sweeper/     # CI failure scanning
│   │   ├── halo-handoff/        # Headless/API handoff
│   │   └── halo-golden-trajectory/  # Step sequence recording + drift detection
│   ├── templates/skills/        # Copy-on-install templates
│   └── config/                  # Grok-Halo config
│
├── grok-halo-runner.sh          # Headless /goal orchestration loop
├── setup-grok-halo.sh           # Installer
├── halo-passk.sh                # pass^k reliability testing
├── halo-regression-dashboard.py # Regression tracker
│
└── .halo/                       # Runtime state
    ├── evidence/                # Typed evidence certificates
    ├── scores/                  # Six-dimension per-cycle scores
    ├── trajectories/            # Golden trajectory recordings
    ├── dashboard/               # Regression reports
    └── passk/                   # pass^k benchmark records
```

## Skills Reference

### halo-init — Project Initialization
- Deep study of codebase (git log, test coverage, architecture patterns)
- Adversarial grill: "PRD says X but codebase has Y — which wins?"
- Risk assessment: secret scanning, CVE detection, rate limiting checks
- Generates story backlog with testable acceptance criteria

*Trigger: `grok halo-init` or manually via `grok -p "$(cat .grok/skills/halo-init/skill.md)"`*
*Allowed tools: Read, Grep, Shell, ListDir*

### halo-build — Build Loop (/goal)
The core autonomous build loop. Wrapped by `grok-halo-runner.sh`.

Phase 1 — Plan:
- Economic pre-check (budget, cost trajectory, circuit breaker)
- Warm-start: read last 3 critiques + full attempt history
- No-progress detection: compare git state to last cycle
- Golden trajectory check: drift >30%? PAUSE

Phase 2 — Execute:
- TDD: write test, implement, verify
- Sprint verification (subagent in parallel)
- Collect evidence: GREEN_TEST, FILE_DIFF, COVERAGE_DELTA

Phase 3 — Verify (spawned subagent):
- Independent subagent in isolated worktree
- Collects remaining evidence
- Returns APPROVED / NEEDS_REVISION / REJECTED

*Invoked by: `grok-halo-runner.sh` or direct `grok goal "..."`*
*Allowed tools: Shell, Edit, Read, Write, ListDir, Grep*

### halo-verify — Independent Verification

A SPANNED subagent that:
1. Checks acceptance criteria testability (weasel-word detection)
2. Collects typed evidence certificates (GREEN_TEST, DEPLOY_OK, etc.)
3. Runs multi-perspective review (functionality, security, edge cases)
4. Returns APPROVED / NEEDS_REVISION / REJECTED

*Invoked by: halo-build phase 3 via `grok spawn 1 "run halo-verify"`*
*Allowed tools: Read, Shell, Grep, ListDir* (no Edit — read-only)

### halo-triage — Daily Health
Quick health summary: failures, pending stories, budget status.
*Trigger: cron or manual*

### halo-ci-sweeper — CI Failure Detective
Scans CI logs for patterns, correlates with recent changes.

### halo-handoff — Task Escalation
When local task exceeds capacity, packages context and hands off to:
- Grok API (`https://api.x.ai/v1`) for heavy compute
- Another machine via SSH/Tailscale
- A human via formatted report

### halo-golden-trajectory — Step Recording
Every APPROVED+DEPLOYED cycle records its step sequence. Future cycles compare against the golden path; >30% drift triggers PAUSE.

## Evidence Protocol

Every build cycle MUST collect typed evidence certificates before APPROVED:

```bash
# After test run
echo "GREEN_TEST: exit_code=$?" > .halo/evidence/test-output-S001.txt
# After deploy
echo "DEPLOY_OK: url=https://preview-abc.vercel.app" > .halo/evidence/deploy-S001.txt
```

The verifier blocks APPROVED if required certificates are missing.

## Safety Systems

| System | What It Prevents |
|--------|-----------------|
| Economic circuit breaker | Unbounded cost burn (6 graduated signals) |
| No-progress detection | Infinite loop on identical state |
| Context window management | Token bloat across Plan→Execute→Verify phases |
| Failure pattern tracking | Repeating known mistakes |
| Denied operations | Accidental `rm -rf`, production pushes, denylist paths |
| Attempt caps | 3 max per story, then human escalation |
| Golden trajectory drift | Deviation from proven step sequences |
| worktree isolation | Subagent can't corrupt main repo state |

## Testing Plan

### Unit Tests (Structural)
```bash
# Benchmark suite — scores 10 dimensions (100 pts)
bash grok-tests/benchmark.sh /root/grok-halo

# Negative tests — intentionally break things to verify benchmark discrimination
bash scripts/bench-negative-tests.sh
```

### pass^k Reliability Tests
```bash
# Run each scenario k times, compute pass^k
bash halo-passk.sh --scenarios halo-scenarios/ --k 5
```

### Regression Detection
```bash
# Track benchmark scores over time
python3 halo-regression-dashboard.py \
  --bench-dir .halo/scores \
  --passk-dir .halo/passk \
  --dash-dir .halo/dashboard \
  --report .halo/dashboard/regression-report.md \
  --baseline-file .halo/dashboard/regression-baseline.json \
  --mode check
```

### Full Cycle End-to-End Test
```bash
# Run the full loop against the Docker sandbox project
bash grok-halo-runner.sh --sandbox
```

### A/B Workflow Comparison
```bash
# Test two versions of a skill against each other
bash grok-tests/ab-interleaved-runner.sh \
  --variant-a .grok/skills/halo-build/skill.md \
  --variant-b .grok/skills/halo-build/skill.test.md \
  --iterations 5
```

## MCP Integration

Grok-Halo works with MCP servers for extended tooling. Example:

```json
{
  "mcpServers": {
    "filesystem": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-filesystem", "/path/to/project"]
    },
    "github": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-github"]
    }
  }
}
```

## License

Apache 2.0 — see LICENSE file.

---

*Built by Gengar. For James. Evidence-first, vibe-never.* `::]`
