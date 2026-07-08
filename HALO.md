# HALO.md — Grok-Halo Configuration

> Grok Build architecture. Hermes runtime. No vibes.

## Spend Thresholds

| Parameter | Value | Notes |
|---|---|---|
| Daily token cap (L2) | 2,000,000 | Hard stop at this limit |
| Per-cycle token estimate | 190,000 | Average — one story start to deployed |
| Per-cycle soft warning | 228,000 | 120% of estimate — log warning |
| Per-cycle hard limit | 300,000 | Flag story as oversized, consider splitting |
| Verifier cost per story | 50,000 | Included in per-cycle total |
| Denial-of-Wallet threshold | 2x normal for 3 consecutive cycles | Emergency PAUSE |

## Cycle Limits

| Parameter | Value | Notes |
|---|---|---|
| Max cycles per day | 20 | Safety cap for runaway prevention |
| Max attempts per story | 3 | After 3, escalate to human |
| Consecutive story failures before pause | 2 | Two stories fail verifier → PAUSE |
| Cycles without deploy before pause | 5 | No checkpoint in 5 cycles → PAUSE |
| Warm-start buffer | 3 cycles | First 3 cycles run cold; directives compound after |
| Trajectory drift detection threshold | 30% | Divergence from last 3 successful cycles → PAUSE |
| Golden trajectory minimum for drift baseline | 3 | Must have 3+ golden trajectories to compare |

## Denylist Paths

These paths are NEVER touched without explicit human override:

```
auth/
payments/
secrets/
infra/
migrations/
.env*
*credentials*
*secret*
```

## Model Settings

| Parameter | Value |
|---|---|
| Primary model | `grok-build-0.1` (Grok Build architecture) |
| Verifier model | `grok-build-0.1` (same, isolated subagent context) |
| Critic model | `grok-build-0.1` |
| Budget checker model | `deepseek-v4-flash` (lightweight — just math) |
| Temperature (impl) | 0.2 |
| Temperature (verifier) | 0.1 |
| Temperature (critic) | 0.3 |

## Worktree Isolation Settings

| Parameter | Value |
|---|---|
| Worktree base | `.halo/worktrees/` |
| Max concurrent worktrees | 3 |
| Isolation strategy | Separate git worktree per cycle branch |
| Cleanup policy | Delete after merge + verifier approve |
| Denylist paths excluded from worktree | Yes — never copied into subagent space |

## Subagent Parallelism

| Parameter | Value |
|---|---|
| Max parallel subagent spawns per cycle | 2 (impl + oracle) OR (verifier + critic) |
| Sequential dependencies | impl → verifier → critic |
| Budget gate | Runs before cycle start, not parallel |
| Subagent context isolation | Each subagent spawns in its own worktree |

## Skill Directory

All build loop skills live in `.grok/skills/`:

```
.grok/skills/
├── halo-build.yaml      # Main build loop
├── halo-verify.yaml     # Verification subagent
├── halo-init.yaml       # First-run project study
├── halo-budget.yaml     # Economic gate
├── halo-critic.yaml     # Post-cycle scoring
├── halo-handoff.yaml    # Cloud escalation
└── user/                # User-defined overrides (gitignored)
```

## Human Gates

- **No auto-merge to production** — Halo deploys previews, human promotes
- **No skipping tests** — every story must pass full test suite before deploy
- **No skipping verification** — every story must pass verifier before deploy
- **All high-risk paths require human review** — denylist paths above always blocked
- **Max 3 implementation attempts per story** — then escalate to human
- **If 2 stories in a row fail verification** → pause and escalate

## Kill Switch

To pause all loops:
1. Set `STATUS: PAUSED` in `STATE.md`
2. Or set `HALO_KILL_SWITCH=true` in environment
3. Or delete `.grok/skills/halo-build.yaml`

---
State: `STATE.md`
Budget: `halo-budget.md`
Run log: `halo-run-log.md`
