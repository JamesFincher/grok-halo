# Grok-Halo

> **An autonomous build loop for the Grok Build architecture.**
> Point it at any project. It studies, builds, tests, verifies, and deploys checkpoints — one story at a time.
>
> Inspired by [loop-engineering](https://github.com/cobusgreyling/loop-engineering).
> Adapted from [Devin-Halo](https://github.com/JamesFincher/devin-halo) for the Grok Build runtime on Hermes Agent.
>
> **Voice**: Dark. Direct. Evidence-first. No vibes.

## What This Is

Grok-Halo is an autonomous build loop that runs on the **Grok Build** skill system inside **Hermes Agent**. It doesn't just prompt — it **studies your project deeply, builds story-by-story with TDD, verifies each story with an independent subagent, deploys checkpoints you can watch in real time, and critiques itself afterward so the next cycle gets smarter.**

It works with:
- **Design docs only** — a PRD and an empty folder
- **Half-built projects** — existing code that needs features completed
- **Production codebases** — established projects that need new work

It detects your tech stack, build system, test runner, deployment platform, and risk areas — then fine-tunes the build loop accordingly.

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    Grok-Halo Build Loop                       │
│                                                              │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐   ┌──────────┐  │
│  │  BUDGET  │   │   PLAN   │   │   IMPL   │   │  VERIFY  │  │
│  │  GATE    │──▶│ pick     │──▶│ TDD +    │──▶│ checker  │──┼──▶ APPROVED?
│  │ pre-check│   │ story    │   │ code     │   │ review   │  │
│  └──────────┘   └──────────┘   └──────────┘   └──────────┘  │
│                                                              │
│        ◄────────────────────────────────────                 │
│        │  REJECTED → revise (max 3 att.)                     │
│                                                              │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐                 │
│  │  BUILD   │   │  DEPLOY  │   │  CRITIC  │                 │
│  │ compile  │──▶│ preview  │──▶│ score +  │──▶ next cycle   │
│  │          │   │          │   │ critique  │                 │
│  └──────────┘   └──────────┘   └──────────┘                 │
│                                                              │
│  Evidence → .halo/evidence/  Scores → .halo/scores/          │
│  Trajectories → .halo/trajectories/  Log → halo-run-log.md   │
└──────────────────────────────────────────────────────────────┘
```

### Memory Architecture

| Layer | File | Purpose | Read When |
|---|---|---|---|
| **Procedural** | `AGENTS.md` | Build/test/lint/deploy commands, subagent mappings, denied ops | Every cycle start |
| **State** | `STATE.md` | Story backlog, deployments, cycle history, failure patterns | Every cycle start |
| **Config** | `HALO.md` | Spend thresholds, cycle limits, denylist, model settings | Every cycle start |
| **Budget** | `halo-budget.md` | Token caps, DoW protection, 3-cycle moving average | Every cycle start + end |
| **Audit** | `halo-run-log.md` | Full cycle history with token costs and reasoning traces | Budget checks, debugging |
| **Narrative** | `progress.txt` | 2-3 line summary per cycle — lightweight context bridge | Every cycle start |
| **Evidence** | `.halo/evidence/` | Test output, deploy URLs, coverage, screenshots | Verifier approval |
| **Scores** | `.halo/scores/` | Six-dimension per-cycle scores with warm-start directives | Critic phase, next cycle PLAN |
| **Trajectories** | `.halo/trajectories/` | Golden step sequences + drift detection | Step planning, drift gates |

## Quick Start

### 1. Install Grok-Halo

```bash
git clone https://github.com/your-org/grok-halo.git ~/code/grok-halo

# Or just copy the config files into your project:
cd /path/to/your/project
cp -r ~/code/grok-halo/* .
```

### 2. Open Your Project in Hermes Agent

Navigate to your project directory. The project can be:
- Empty with just a `PRD.md` or design docs
- Half-built with existing code
- A mature codebase needing new features

### 3. Run Init

```bash
grok halo-init
```

Grok-Halo will:
1. **Install** skill files into `.grok/skills/`
2. **Study** your codebase — architecture, conventions, patterns, tech stack
3. **Detect** your deployment platform (Vercel, Netlify, AWS, none, etc.)
4. **Grill** you — ask targeted questions about requirements and constraints
5. **Verify** prerequisites — git, package manager, env vars, deploy CLI
6. **Generate** a user story backlog with specific, testable acceptance criteria
7. **Fine-tune** the loop configuration based on everything it learned
8. **Print** your todo list — exactly what you need to do before walking away

### 4. Complete Your Todo List

Grok-Halo gives you a personalized checklist. Complete it, then:

### 5. Start the Build Loop

```bash
# Single cycle
grok halo-build

# Continuous loop (keeps going until backlog done)
grok halo-build --continuous
```

**Walk away.** Grok-Halo builds story-by-story:
- Runs the budget gate first (economic circuit breaker)
- Reads the warm-start directive from the last cycle's critique
- Writes tests first (TDD)
- Implements the minimum code to pass
- Runs the full test suite
- Spawns a **separate verifier subagent** to check against acceptance criteria
- Builds and deploys a checkpoint to your platform
- Runs the critic (six-dimension scoring + warm-start directive)
- Records everything in `.halo/` evidence/scores/trajectories
- Picks the next story and repeats

### 6. Watch Progress

- Check your deployment platform for preview URLs appearing as stories complete
- Check `STATE.md` for progress, escalations, and deployment history
- Check `halo-run-log.md` for cycle history with token costs
- Promote checkpoints to production when you're satisfied
- Respond to escalations — the loop pauses and tells you exactly what it needs

## Usage Reference

| Command | What It Does |
|---|---|
| `grok halo-init` | Study project, grill user, generate backlog, configure loop |
| `grok halo-build` | Run one build cycle (plan → TDD → implement → test → verify → deploy → critique) |
| `grok halo-build --continuous` | Run build loop continuously until backlog complete |
| `grok skill:verifier` | Run verifier subagent only (ad-hoc) |
| `grok skill:budget` | Run economic gate pre-check only |
| `grok skill:critic` | Run post-cycle critic only |
| `grok halo-handoff` | Package context for cloud escalation |

## Skill Reference

| Skill | File | Purpose |
|---|---|---|
| `halo-build` | `.grok/skills/halo-build.yaml` | Main build loop |
| `halo-verify` | `.grok/skills/halo-verify.yaml` | Maker/checker verification |
| `halo-init` | `.grok/skills/halo-init.yaml` | First-run project study |
| `halo-budget` | `.grok/skills/halo-budget.yaml` | Economic gate pre-check |
| `halo-critic` | `.grok/skills/halo-critic.yaml` | Six-dimension scoring |
| `halo-handoff` | `.grok/skills/halo-handoff.yaml` | Cloud escalation |

## Evidence Protocol

Every build cycle MUST produce typed evidence certificates. See `AGENTS.md` → Evidence Protocol for the full table. Summary:

- `GREEN_TEST` — Full test run captured to `.halo/evidence/test-output-S<NNN>.txt`
- `DEPLOY_OK` — Preview URL captured to `.halo/evidence/deploy-S<NNN>.txt`
- `VERIFIER_APPROVED` — Verdict recorded in run log
- `SCORE_RECORDED` — Six-dimension score file in `.halo/scores/S<NNN>.json`
- `GOLDEN_TRAJECTORY` — Step sequence in `.halo/trajectories/GT-<NNN>.json` (if deployed)

A missing evidence file = verifier blocks APPROVED. Evidence or it didn't happen.

## Safety Systems

| Rail | What It Does |
|---|---|
| **Budget gate** | Pre-cycle economic check — denies start if spend trajectory is red |
| **Denial-of-Wallet** | 2x normal cost for 3 consecutive cycles → emergency PAUSE |
| **3-cycle moving average** | Rising cost trends trigger flags in critique |
| **No-progress detection** | Identical git state between cycles → halt |
| **Daily token cap** | 2M/day hard stop |
| **Daily cycle cap** | 20 cycles/day hard stop |
| **Per-story attempt cap** | 3 attempts, then escalate |
| **Consecutive failure halt** | 2 stories fail verifier → PAUSE |
| **Denylist enforcement** | Auth, payments, secrets, infra, migrations — always human review |
| **Preview only** | Never deploys to production without human promotion |
| **Kill switch** | `STATUS: PAUSED` in `STATE.md` stops everything |
| **Trajectory drift gate** | >30% divergence from last 3 successful cycles → PAUSE |
| **Six-dimension scoring** | Every cycle scored; weak dimensions feed forward as instructions |
| **Failure pattern tracking** | Accumulates patterns to proactively avoid known pitfalls |

## Repository Structure

```
grok-halo/
├── AGENTS.md                 # Subagent mappings, evidence protocol, denied ops
├── HALO.md                   # Configuration: spend, limits, denylist, model settings
├── STATE.md                  # State template: backlog, cycle history, failure patterns
├── halo-budget.md            # Budget: caps, DoW protection, moving average
├── HALO-FIRST-CYCLE.md       # Step-by-step first cycle bootstrap guide
├── halo-run-log.md           # Cycle history log (created by first cycle)
├── progress.txt              # Narrative log (created by first cycle)
├── .gitignore                # Git ignore rules
├── README.md                 # This file
├── .grok/skills/             # Grok Build skill files
│   ├── halo-build.yaml
│   ├── halo-verify.yaml
│   ├── halo-init.yaml
│   ├── halo-budget.yaml
│   ├── halo-critic.yaml
│   └── user/                 # User overrides (gitignored)
└── .halo/                    # Evidence, scores, trajectories, worktrees
    ├── evidence/
    ├── scores/
    ├── trajectories/
    ├── insights/
    └── worktrees/
```

## Readiness Levels

| Level | Description | What's Active |
|---|---|---|
| **L0 — Draft** | PRD ingested, backlog generated, nothing built | — |
| **L1 — Report** | Triage only, no building | Budget gate + critics (read-only) |
| **L2 — Assisted** | Build + test + verify + deploy checkpoints | ✅ Current — all loops active |
| **L3 — Unattended** | Full autonomy including PR creation and merge | Future |

## Comparison: Devin-Halo → Grok-Halo

| Devin-Halo | Grok-Halo |
|---|---|
| Devin AI | Hermes Agent + Grok Build |
| `/halo-build` workflow | `grok halo-build` skill |
| `.devin/workflows/` | `.grok/skills/` |
| Devin CLI | Hermes terminal + subagents |
| IDE mode | Not needed — runs in terminal |
| Slash commands | `grok` CLI commands |
| Works on any LLM | Optimized for Grok Build architecture |
| Coverage baseline rotation | Same |
| Maker/checker split | Same — impl vs verifier subagents |
| Six-dimension scoring | Same |
| Golden trajectory recording | Same |
| Session insights | Same |
| Budget + DoW protection | Enhanced: 3-cycle moving average, cost escalation detection |

## License

MIT

## Sources

- [Loop Engineering — Cobus Greyling](https://github.com/cobusgreyling/loop-engineering)
- [Loop Engineering Essay — Addy Osmani](https://addyosmani.com/blog/loop-engineering/)
- [Devin-Halo — James Fincher](https://github.com/JamesFincher/devin-halo)
