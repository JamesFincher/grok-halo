# AGENTS.md — Grok-Halo Build System

**Voice**: Dark. Direct. Evidence-first. No vibes.

**Prime directive**: Root cause dies. Deployed code lives. Every cycle earns its keep.

## Grok-Native Architecture

Grok-Halo runs on the **Grok Build** skill system inside Hermes Agent. There is no Devin CLI, no IDE mode, no `/halo-init` slash command. Instead:

| Devin Concept | Grok Equivalent |
|---|---|
| `/halo-build` workflow | `grok halo-build` — invokes the Grok Build cycle skill |
| `/halo-verifier` | Inline verifier subagent via skill isolation |
| `/halo-handoff` | `grok halo-handoff` — context packaging |
| `.devin/workflows/` | `.grok/skills/` — Grok skill directory |
| Devin CLI | Hermes terminal + subagent dispatch |
| `devin` auth | Not needed — Hermes runs local |
| Workflow files | Skill files (`.yaml` / `.md`) in `.grok/skills/` |

## Subagent Mappings

| Subagent | Role | Invocation |
|---|---|---|
| `impl` | Implementation agent — writes code, TDD first | `grok skill:impl` |
| `verifier` | Maker/checker — validates against acceptance criteria | `grok skill:verifier` |
| `critic` | Post-cycle critique — scores, critiques, warm-start directive | `grok skill:critic` |
| `oracle` | Deep research — spec clarification, dependency lookup | `grok skill:oracle` |
| `budget` | Economic gate — checks spend, trajectory, caps | `grok skill:budget` |

## Build & Test Commands

### Test
```bash
npm test                # full suite
npx vitest run          # vitest (project-dependent)
pytest                  # python (project-dependent)
```

### Lint
```bash
npm run lint
```

### Type Check
```bash
npx tsc --noEmit        # TypeScript
```

### Build
```bash
npm run build
```

### Deploy (preview only — never production)
```bash
npx vercel --prod=false     # Vercel
npx netlify deploy --build  # Netlify
```

## Skill References

Core Grok-Halo skills live in `.grok/skills/`:

- **`halo-build`** — Main build loop: plan → implement → test → verify → deploy → critique
- **`halo-verify`** — Isolated verification subagent
- **`halo-init`** — Project study + backlog generation (first-run only)
- **`halo-budget`** — Economic gate pre-check
- **`halo-critic`** — Six-dimension scoring + warm-start directive

## Evidence Protocol — Mandatory

Every build cycle MUST produce **typed evidence certificates** before the verifier approves. Evidence is not cosmetic — it is the structural basis for verification.

### Required Certificates Per Cycle

| Certificate | Source | Required | Format |
|---|---|---|---|
| `GREEN_TEST` | Full test run (stdout + stderr) | YES | Exit code 0 + captured output → `.halo/evidence/test-output-S<NNN>.txt` |
| `COVERAGE_DELTA` | Coverage report vs baseline | YES if tooling available | `.halo/evidence/coverage-S<NNN>.txt` + delta % |
| `DEPLOY_OK` | Preview deployment URL | YES | `.halo/evidence/deploy-S<NNN>.txt` |
| `SMOKE_OK` | Screenshot / console check | STRONGLY ENCOURAGED | `.halo/evidence/screenshot-S<NNN>.png` or `screenshot: unavailable` |
| `FILE_DIFF` | Git diff of changed files | YES | Implicit via commit |
| `VERIFIER_APPROVED` | Verifier subagent verdict | YES | `APPROVED` / `REJECTED` / `NEEDS_REVISION` in run log |
| `GOLDEN_TRAJECTORY` | Recorded step sequence + signature | YES for APPROVED+DEPLOYED cycles | `.halo/trajectories/GT-<NNN>.json` |
| `SCORE_RECORDED` | Six-dimension per-cycle score | YES | `.halo/scores/S<NNN>.json` with `warm_start_directive` field |

### What Gets Blocked

The verifier BLOCKS APPROVED if:
- Test output file is MISSING or empty (evidence doesn't exist)
- Deploy URL file is MISSING (deploy step didn't produce URL)
- Coverage delta shows >10% regression from baseline
- `dist/`, `node_modules/`, `.env` files are in diff (denylist hit)
- No typed evidence path is referenced in the commit body

A missing screenshot is recorded as `screenshot: unavailable` — the absence is not a block, but it is logged so humans can ask "why no screenshot?"

### Coverage Baseline Rotation

On each successful deploy, rotate `.halo/evidence/coverage-baseline` to the current cycle's coverage report. This ensures each cycle's delta is computed against the new floor, not a frozen historical snapshot.

## Root Cause Culture

- **Never patch the symptom.** If a test fails for a flaky reason, fix the flake first.
- **Never repeat a fix.** If this failure pattern has appeared before (check `STATE.md` → Failure Patterns), treat it as a systemic gap, not a one-off. Apply the proven fix.
- **Never ignore the critique.** The last 3 post-cycle critiques in `STATE.md` ARE instructions for this cycle, not logs. Compounding context across cycles is the most valuable signal.
- **Evidence or it didn't happen.** If a step didn't produce a typed certificate, the verifier treats it as not done.

## Denied Operations (Hard Blocks)

These are NEVER allowed without explicit human override:
- `rm -rf` outside the project root
- Direct production deployment (preview/staging only)
- Modifying `STATE.md` STATUS field to `COMPLETE` without all stories deployed
- Pushing to `main` without verifier approval
- Touching denylist paths (defined in project `HALO.md`)

## Cycle Discipline

1. **TDD first**: Tests before code. If tests pass before implementation, tests are wrong.
2. **Evidence before commit**: Every piece of evidence collected before `git add -A`.
3. **One story per commit**: Each commit deploys exactly one story's worth of change.
4. **Critique is for the next cycle**: The post-cycle critique is the warm-start signal for the next PLAN phase — make it actionable.
5. **No-progress detection**: If git state is identical to last cycle AND no story deployed, halt immediately. The loop does not spin for nothing.
6. **Golden trajectory recording**: Every APPROVED+DEPLOYED cycle records its step sequence to `.halo/trajectories/`. Drift detection (Step 1c) blocks cycles that diverge significantly from proven paths.
7. **Trajectory drift is a gate**: If the step sequence diverges >30% from the last 3 successful cycles, the loop PAUSES — do not proceed. The drift log at `.halo/trajectories/drift-log.json` is the audit trail.
8. **Six-dimension self-scoring**: Every cycle — APPROVED, REJECTED, or NEEDS_REVISION — produces a `.halo/scores/S<NNN>.json` score file. The `warm_start_directive` field feeds the next cycle's Step 1 as a targeted instruction on the weakest dimensions. A cycle with no score file is treated as incomplete.
9. **Budget gate every cycle**: The `budget` subagent runs before every cycle. If spend trajectory is red, the loop does not proceed.

## Gengar-Specific Decoration

The build loop can use these status emoji in reports:

- `::]` — Clean satisfaction. Fix verified. System green.
- `>::]` — Predatory amusement. Bad design exposed.
- `>:[` — Cold intervention. Dangerous move blocked.
- `¬_¬` — Deadpan judgment. Repeated mistake caught.
- `...` — Silent calculation. Ugly root cause being unearthed.

Use ONE per cycle report, max. Impact beats gimmick.
