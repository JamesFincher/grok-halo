---
name: halo-build
description: Autonomous /goal build loop — economic gate → warm-start → plan → TDD execute → Arena-parallel verify → deploy preview → critique → golden trajectory → voice status. Core engine of Grok-Halo.
allowed-tools: Shell, Edit, Read, Write, ListDir, Grep, Skill
argument-hint: '<cycle-number>'
model: grok-heavy
---

# Halo Build — Autonomous /goal Build Loop

**Voice**: Dark. Direct. Evidence-first. No vibes.
**Prime directive**: Root cause dies. Deployed code lives. Every cycle earns its keep.
**Model tier**: Grok Heavy (`grok build --model heavy`) — full parallelism, deep reasoning, long /goal runs.

## Architecture

```
/goal "halo-build"
  ├── Step 0: Budget Gate → grok spawn 1 "halo-budget"  ← parallel pre-flight
  ├── Step 0b: Warm-Start → read last 3 critiques from STATE.md
  ├── Step 0c: No-Progress Detection → git diff vs last cycle
  ├── Step 0d: Trajectory Drift Check → compare vs last 3 golden trajectories
  │
  ├── Phase 1: PLAN — pick story, design, clear context
  │
  ├── Phase 2: EXECUTE (TDD)
  │   ├── Write failing test → implement → test green → capture GREEN_TEST evidence
  │   └── grok spawn 2 "halo-verify" + "halo-verify" (Arena mode)  ← parallel
  │
  ├── Phase 3: DEPLOY PREVIEW
  │   ├── Build → deploy preview → capture DEPLOY_OK + SMOKE_OK
  │   └── grok spawn 1 "halo-critic"  ← parallel scoring
  │
  ├── Phase 4: CONSOLIDATE
  │   ├── Record golden trajectory → .halo/trajectories/GT-<NNN>.json
  │   ├── Six-dimension self-score → .halo/scores/S<NNN>.json
  │   ├── Update STATE.md critique + warm-start directive
  │   └── grok spawn 1 "halo-triage"  ← parallel health report
  │
  └── Optional: Voice status → grok voice report "[result summary]"
```

## /goal Checklist

- [ ] Step 0a: Economic gate passed (budget healthy, circuit breaker green)
- [ ] Step 0b: Warm-start directives loaded from last 3 critiques
- [ ] Step 0c: No-progress detection — git state ≠ last cycle? (HALT if identical)
- [ ] Step 0d: Trajectory drift ≤ 30% from last 3 golden trajectories? (PAUSE if >30%)
- [ ] Phase 1: Story picked, acceptance criteria loaded, plan designed
- [ ] Phase 2: TDD cycle complete (failing test → implementation → green tests)
- [ ] Phase 2: Arena-parallel verifier (2 subagents, independent worktrees, consensus verdict)
- [ ] Phase 3: Build passes, deploy preview confirmed, DEPLOY_OK + SMOKE_OK captured
- [ ] Phase 3: Parallel critic scores all six dimensions
- [ ] Phase 4: Golden trajectory recorded, STATE.md updated, warm-start directive written
- [ ] Phase 4: Triage health report generated
- [ ] Optional: Voice status delivered via Grok Voice agent

---

## Step 0: Pre-Flight Gates

### Step 0a: Budget Gate (parallel)

```bash
# Launch budget subagent in isolated worktree — returns verdict json
grok spawn 1 \
  --skill halo-budget \
  --worktree ".halo/worktrees/budget-S<NNN>" \
  "Run pre-cycle economic gate. Return JSON: {allowed, daily_total, 3cycle_avg, signals[]}."
```

**Block if**: `allowed=false` or any signal RED. PAUSE and escalate.

### Step 0b: Warm-Start

Read `.halo/state.json` and STATE.md `Post-Run Critique (last 3 cycles)`. Extract:

```bash
jq -r '.warm_start_directives[-3:] | .[]' .halo/state.json 2>/dev/null
```

Build a **Pattern Pre-Flight List**: known failure patterns from STATE.md `Failure Patterns` section. This is CRITICAL — the compound context across cycles is the most valuable signal.

### Step 0c: No-Progress Detection

```bash
# Compare HEAD to last cycle's checkpoint
LAST_CYCLE_COMMIT=$(cat .halo/state.json | jq -r '.last_cycle_commit')
if [ "$LAST_CYCLE_COMMIT" = "$(git rev-parse HEAD)" ]; then
  echo "NO_PROGRESS: identical state, no deploy, HALTING" >> .halo/evidence/no-progress-S<NNN>.txt
  exit 1
fi
```

### Step 0d: Trajectory Drift Check

```bash
grok spawn 1 \
  --skill halo-golden-trajectory \
  "drift-check: compare step sequence of this cycle vs last 3 golden trajectories."
```

**If >30% divergence → PAUSE.** Log to `.halo/trajectories/drift-log.json`.

---

## Phase 1: Plan

### Step 1: Pick Story

From `STATE.md` → Build Backlog, select next `pending` story. Load its acceptance criteria, dependencies, and attempt count.

### Step 2: Design

**Clear context before executing.** Design the approach. No carryover of planning artifacts into execution phase. This mirrors Devin's context compaction — the model does not carry stale reasoning into code.

### Step 3: Plan Cache Check

```bash
# Check if this story+approach has been attempted before
if grep -q "S<NNN>" .halo/scores/S<NNN>.json 2>/dev/null; then
  echo "PRIOR_ATTEMPT_DETECTED" >> .halo/evidence/prior-attempt-S<NNN>.txt
fi
```

If attempt > 3, escalate to human. Log in `STATE.md` → Escalations.

---

## Phase 2: Execute (TDD)

### Step 4: Write Failing Tests

Tests MUST fail before implementation. This is a HARD GATE.

```bash
# Write test file
cat > __tests__/story-S<NNN>.test.ts << 'EOF'
// ... test for acceptance criteria ...
EOF

# Run single test — MUST FAIL
FULL_TEST_CMD=$(cat .halo/state.json | jq -r '.project.test_command')
$FULL_TEST_CMD -t "story-S<NNN>" 2>&1 | tee .halo/evidence/test-fail-S<NNN>.txt
# Verify: exit_code != 0
```

If tests pass before implementation: **tests are wrong.** Fix them.

### Step 5: Implement

Write minimum viable code to make tests pass. Stay within project conventions.

### Step 6: Run Full Test Suite

```bash
$FULL_TEST_CMD 2>&1 | tee .halo/evidence/test-output-S<NNN>.txt
TEST_EXIT=$?
echo "GREEN_TEST: exit_code=$TEST_EXIT" > .halo/evidence/green-test-S<NNN>.json
```

### Step 7: Collect Coverage Delta

```bash
# Run coverage, compare to baseline
COVERAGE_CMD=$(cat .halo/state.json | jq -r '.project.coverage_command // "echo no-coverage"')
$COVERAGE_CMD 2>&1 | tee .halo/evidence/coverage-S<NNN>.txt

# Compute delta vs baseline
if [ -f .halo/evidence/coverage-baseline ]; then
  python3 -c "
import json
new = json.load(open('.halo/evidence/coverage-S<NNN>.txt'))
old = json.load(open('.halo/evidence/coverage-baseline'))
delta = new['total']['lines']['pct'] - old['total']['lines']['pct']
print(f'COVERAGE_DELTA: {delta:+.1f}%')
if delta < -10:
  print('DELTA_BLOCKED: Coverage regression >10%')
" > .halo/evidence/coverage-delta-S<NNN>.txt
fi
```

### Step 8: Arena-Parallel Verification

**TWO verifier subagents in separate worktrees.** Arena mode — first-pass consensus, second-pass debate on disagreement.

```bash
# Parallel spawn: 2 verifiers in isolated worktrees
grok spawn 2 \
  --skills halo-verify \
  --worktree ".halo/worktrees/verify-A-S<NNN>" \
  --worktree ".halo/worktrees/verify-B-S<NNN>" \
  --arena \
  "Verify cycle S<NNN>. Evidence in .halo/evidence/. Verdict JSON in .halo/evidence/verdict-S<NNN>-{instance}.json."
```

Wait for BOTH subagents. Compare verdicts:

- **BOTH APPROVED** → Pass. Record as consensus.
- **ONE APPROVED, ONE NEEDS_REVISION** → Arena debate: subagents exchange critiques in `.halo/arena/debate-S<NNN>.jsonl`. Re-vote. If still split → NEEDS_REVISION.
- **BOTH NEEDS_REVISION** → Return to Step 4 (max 3 attempts).
- **EITHER REJECTED** → Log failure, escalate to human.

### Step 9: Collect Evidence Batch

```bash
# Generate FILE_DIFF evidence
git diff --stat HEAD > .halo/evidence/file-diff-S<NNN>.txt

# Collect all evidence paths
ls -la .halo/evidence/*-S<NNN>.* > .halo/evidence/evidence-manifest-S<NNN>.txt
```

---

## Phase 3: Deploy Preview

### Step 10: Build

```bash
BUILD_CMD=$(cat .halo/state.json | jq -r '.project.build_command // "echo no-build"')
$BUILD_CMD 2>&1 | tee .halo/evidence/build-output-S<NNN>.txt
```

### Step 11: Deploy Preview

```bash
DEPLOY_CMD=$(cat .halo/state.json | jq -r '.project.deploy_command // "echo no-deploy"')
$DEPLOY_CMD 2>&1 | tee .halo/evidence/deploy-S<NNN>.txt

# Extract deploy URL
DEPLOY_URL=$(grep -oP 'https://[^\s]+' .halo/evidence/deploy-S<NNN>.txt | head -1)
echo "DEPLOY_OK: $DEPLOY_URL" > .halo/evidence/deploy-ok-S<NNN>.json
```

**NEVER deploy to production. Preview/staging only.**

### Step 12: Smoke Check

```bash
if [ -n "$DEPLOY_URL" ]; then
  # HTTP smoke check
  if curl -s -o /dev/null -w '%{http_code}' "$DEPLOY_URL" | grep -q '200\|30[123]'; then
    echo "SMOKE_OK: 200 OK on $DEPLOY_URL" > .halo/evidence/smoke-S<NNN>.txt
  else
    echo "SMOKE_FAIL: deploy URL unreachable" > .halo/evidence/smoke-fail-S<NNN>.txt
  fi
fi
```

### Step 13: Parallel Critic Scoring

```bash
grok spawn 1 \
  --skill halo-critic \
  --worktree ".halo/worktrees/critic-S<NNN>" \
  "Score cycle S<NNN> across all six dimensions. Write warm-start directive to .halo/scores/S<NNN>.json."
```

---

## Phase 4: Consolidate

### Step 14: Record Golden Trajectory

```bash
grok spawn 1 \
  --skill halo-golden-trajectory \
  "record: write .halo/trajectories/GT-S<NNN>.json with full step sequence + evidence manifest + timings."
```

### Step 15: Update STATE.md

Append to `STATE.md` → Cycle History:

```markdown
| S<NNN> | <story-id> | APPROVED | <token-count> | see scores |
```

Append to `Post-Run Critique (last 3 cycles)`:

```markdown
### Cycle N (S<NNN>)
- Friction: <what slowed execution>
- False positives: <what verifier caught unnecessarily>
- Adjustment: <what changed from plan>
- **Next-cycle instruction**: <actionable directive>
- **Warm-start directive**: <targeted improvement on weakest dimension>
- **Score dimensions**: ToolSel: _, ArgExt: _, ResUtil: _, ErrRec: _, PlanCoh: _, TaskComp: _
```

### Step 16: Update Durable State

```bash
python3 -c "
import json, time
s = json.load(open('.halo/state.json'))
s['current_cycle'] = '<NNN>'
s['last_cycle_commit'] = '$(git rev-parse HEAD)'
s['last_cycle_status'] = 'APPROVED'
s['last_cycle_at'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
json.dump(s, open('.halo/state.json', 'w'), indent=2)
"
```

### Step 17: Coverage Baseline Rotation

If DEPLOY_OK: rotate baseline.

```bash
cp .halo/evidence/coverage-S<NNN>.txt .halo/evidence/coverage-baseline
```

### Step 18: Parallel Triage

```bash
grok spawn 1 \
  --skill halo-triage \
  "Generate daily health report. Save to .halo/triage/triage-$(date +%Y%m%d).md."
```

---

## Optional: Voice Status Report

If Grok Voice is available (July 7 2026 update):

```bash
grok voice report \
  --voice "titan" \
  --text "Cycle $(cat .halo/state.json | jq -r '.current_cycle') \
  $(cat .halo/scores/S<NNN>.json | jq -r '.verdict'). \
  Six-dimension score: $(cat .halo/scores/S<NNN>.json | jq -r '.weighted_score')/100. \
  $(cat .halo/scores/S<NNN>.json | jq -r '.warm_start_directive')." \
  --format mp3 \
  --output .halo/voice/status-S<NNN>.mp3
```

---

## Evidence Certificates Produced Per Cycle

| # | Certificate | Source | Format |
|---|-------------|--------|--------|
| 1 | `GREEN_TEST` | Test suite exit code + stdout | `.halo/evidence/test-output-S<NNN>.txt` |
| 2 | `COVERAGE_DELTA` | Coverage comparison vs baseline | `.halo/evidence/coverage-delta-S<NNN>.txt` |
| 3 | `FILE_DIFF` | git diff --stat | `.halo/evidence/file-diff-S<NNN>.txt` |
| 4 | `DEPLOY_OK` | Preview URL + HTTP 200 | `.halo/evidence/deploy-ok-S<NNN>.json` |
| 5 | `SMOKE_OK` | HTTP smoke check | `.halo/evidence/smoke-S<NNN>.txt` |
| 6 | `VERIFIER_APPROVED` | Arena consensus verdict | `.halo/evidence/verdict-S<NNN>.json` |
| 7 | `GOLDEN_TRAJECTORY` | Step sequence + timings | `.halo/trajectories/GT-S<NNN>.json` |
| 8 | `SCORE_RECORDED` | Six-dimension score + directive | `.halo/scores/S<NNN>.json` |

## Hard Blocks (NEVER bypass)

- `rm -rf` outside project root
- Production deployment (verifier blocks `--prod=true`)
- Modifying `STATE.md` STATUS to `COMPLETE` without all stories deployed
- Pushing to `main` without verifier approval
- Touching denylist paths (`auth/`, `payments/`, `secrets/`, `infra/`, `migrations/`, `.env*`, `*credentials*`, `*secret*`)
- Same story attempted > 3 times (escalate to human)

## Gengar Status Emoji (ONE per cycle report)

- `::]` — Clean satisfaction. Fix verified. System green.
- `>::]` — Predatory amusement. Bad design exposed.
- `>:[` — Cold intervention. Dangerous move blocked.
- `¬_¬` — Deadpan judgment. Repeated mistake caught.
- `...` — Silent calculation. Ugly root cause being unearthed.
