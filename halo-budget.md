# Halo Budget — Grok-Halo Build

## Daily Token Caps

| Level | Daily Cap | Build Cycles | Sub-agent Spawns | Auto-deploy |
|---|---|---|---|---|
| L1 — Report | 100k | 0 | 0 | No |
| L2 — Assisted | 2M | 20 | 2 per cycle | Yes (preview only) |
| L3 — Unattended | 5M | 50 | 3 per cycle | Yes (preview + PR) |

**Current level**: L2 — Assisted

## Per-Loop Budget

| Loop | Cadence | Est. Tokens/Cycle | Daily Cap | Early Exit |
|---|---|---|---|---|
| Build | Continuous | ~190k | 2M | Yes — if backlog empty or all stories blocked |
| Verifier | Per story | ~50k | Included in build | N/A |
| Budget Gate | Per cycle | ~5k | Included in build | N/A |
| Critic | Per cycle | ~15k | Included in build | N/A |

## Build Cycle Token Breakdown

| Phase | Est. Tokens | Notes |
|---|---|---|
| Read state + pick story | ~5k | Small context read |
| Budget gate pre-check | ~5k | Economic circuit breaker |
| Write tests (TDD) | ~30k | Test design for acceptance criteria |
| Implement feature | ~80k | Code generation |
| Run test suite | ~5k | Execute + parse results |
| Verifier subagent | ~50k | Independent review against criteria |
| Build project | ~5k | Execute build + parse |
| Deploy checkpoint | ~5k | Execute deploy + parse URL |
| Critic scoring | ~15k | Six-dimension score + warm-start directive |
| **Total per cycle** | **~190k** | One story from start to deployed |

## Kill Switch

To pause all loops:
1. Set `STATUS: PAUSED` in `STATE.md`
2. Or set `HALO_KILL_SWITCH=true` in environment
3. Or delete `.grok/skills/halo-build.yaml`

## Denial-of-Wallet (DoW) Protection

The Denial-of-Wallet circuit breaker prevents runaway token consumption. It fires when the loop burns tokens without producing deployable output.

| Threshold | Action |
|---|---|
| 2x normal cost for 3 consecutive cycles without deploy | Emergency PAUSE + human escalation |
| Per-cycle token cost trending up >10% over 3 cycles | Flag in critique: context bloat or complexity increase |
| 3-cycle moving average > 250k tokens | Soft warning in post-cycle critique |
| 3-cycle moving average > 350k tokens | Pause — unsustainable burn rate |

## Economic Circuit Breaker — Pre-Cycle Check

Before every build cycle, the `budget` subagent reads `halo-run-log.md` and computes:

1. **Running token total** for today (actual, not estimate)
2. **Per-cycle token trajectory** over last 3 cycles (increasing, stable, decreasing)
3. **3-cycle moving average** of token spend
4. **Verifier rejection ratio** for the last 5 stories
5. **Cycles since last deploy** — if >= 5, do not start next cycle
6. **Cost escalation detection** — if 3-cycle avg is trending up >10% per cycle, flag

If ANY of these signals is RED → set `STATUS: PAUSED` and escalate with the specific signal.

### Economic Gate — Quick Reference

| Signal | Threshold | Action |
|---|---|---|
| Daily cap exceeded | > 2M tokens today | Abort, PAUSE |
| Cycle cap exceeded | > 20 cycles today | Abort, PAUSE |
| DoW — 3-cycle avg + no deploy | 2x normal cost, 3 cycles, no deploy | Emergency PAUSE |
| Cost escalation | Per-cycle cost trending up >10% over 3 cycles | Flag in critique |
| No deploy | Cycles since last deploy >= 5 | PAUSE |
| Verifier rejection rate | 4/5 last stories rejected | PAUSE — systemic quality failure |
| Same story > 3 attempts | Count(attempts) > 3 | Escalate — uneconomical |

## Budget Check Protocol

At the **start** of each build cycle:
1. Read `halo-budget.md` and `halo-run-log.md`
2. Sum tokens used today
3. Count build cycles completed today
4. Compute 3-cycle moving average
5. If any signal is red → abort, set `STATUS: PAUSED`, escalate
6. If all green → proceed with cycle

At the **end** of each build cycle:
1. Append token estimate to `halo-run-log.md`
2. Increment cycle count for today
3. Record actual vs estimated cost in post-cycle critique
4. Update per-cycle cost trajectory in `STATE.md`
