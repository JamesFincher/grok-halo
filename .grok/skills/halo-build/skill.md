---
name: halo-build
description: Autonomous build loop — TDD, evidence collection, parallel verification, preview deploy. Core of Grok-Halo.
allowed-tools: Shell, Edit, Read, Write, ListDir, Grep
argument-hint: <cycle-number>
---

# Halo Build — Autonomous /goal Build Loop

## /goal Checklist

- [ ] Economic pre-check (budget, cost trajectory, circuit breaker)
- [ ] Warm-start (read last 3 critiques + full attempt history)
- [ ] No-progress detection (compare git state to last cycle)
- [ ] Golden trajectory check (drift >30% from last 3? → PAUSE)
- [ ] Phase 1 — Plan: pick story, design approach, clear context
- [ ] Phase 2 — Execute: TDD (write test → implement → test passes)
- [ ] Phase 3 — Verify: spawn subagent for independent verification
- [ ] Collect evidence (GREEN_TEST, FILE_DIFF, COVERAGE_DELTA)
- [ ] Deploy preview (NOT production)
- [ ] Collect deploy evidence (DEPLOY_OK, SMOKE_OK)
- [ ] Post-cycle critique → update STATE.md
- [ ] Record golden trajectory
- [ ] Six-dimension self-score

## Phase 1: Plan

### Step 0a: No-Progress Detection
Compare working directory state to last cycle's checkpoint:
```bash
git stash list | head -3
# If identical state detected AND no story deployed → HALT
```
If detected, log to failure patterns and PAUSE.

### Step 0b: Economic Circuit Breaker
Read running cost from `.halo/passk/running-total`. If any EMERGENCY signal triggered in `halo-budget.md`, PAUSE and escalate.

### Step 0c: Golden Trajectory Drift Check
If `.halo/trajectories/` has 3+ previous cycles, compare step sequence to last 3. If >30% divergence, PAUSE.

### Step 0d: Warm-Start
Read the last 3 post-cycle critiques from STATE.md. Extract warm-start directives. Build a Pattern Pre-Flight List of known failures.

### Step 1: Pick Story
Select the next `pending` story from STATE.md. Read its acceptance criteria.

### Step 2: Plan Implementation
Design approach. **Clear context.** End of Plan phase — no carryover of planning artifacts into execution.

## Phase 2: Execute

### Step 3: TDD — Write Tests
Write failing test(s) for the acceptance criteria first. **If tests pass before implementation, fix the tests.**

### Step 4: Implement
Write code to make tests pass. Minimum viable change.

### Step 5: Run Tests
```bash
npm test || pytest || cargo test
```
**CAPTURE OUTPUT:** `echo "exit=$?" > .halo/evidence/test-output-S<NNN>.txt`

### Step 6: Collect Coverage
```bash
npm run coverage -- --json 2>/dev/null || true
cp coverage/coverage-final.json .halo/evidence/coverage-S<NNN>.txt 2>/dev/null
```

### Step 7: Collect Evidence
```bash
echo "GREEN_TEST: exit_code=$?" > .halo/evidence/test-output-S<NNN>.txt
git diff --stat > /tmp/file_diff_S<NNN>.txt 2>/dev/null || true
```

**Clear context.** End of Execute phase.

## Phase 3: Verify (Parallel Subagent)

### Step 8: Spawn Verifier
```bash
grok spawn 1 "Run halo-verify. Evidence dir: .halo/evidence/. Cycle: S<NNN>."
```

Wait for subagent to complete. Read its verdict from stdout or `.halo/evidence/verdict-S<NNN>.txt`.

### Step 9: Act on Verdict
- **APPROVED** → Proceed to build and deploy
- **NEEDS_REVISION** → Return to Step 3 (max 3 attempts)
- **REJECTED** → Log failure, escalate to human

### Step 10: Build
```bash
npm run build || cargo build || go build
```

### Step 11: Deploy Preview
```bash
npx vercel --prod=false 2>&1 | tee .halo/evidence/deploy-S<NNN>.txt
# OR: npx netlify deploy --build
```
**NEVER deploy to production.**

### Step 12: Post-Cycle Critique
Record in STATE.md → WarmStartCritiques:
- What went well?
- What failed? (exact errors)
- What should earlier phases have caught?
- Estimated actual cost vs budget

### Step 13: Record Golden Trajectory
Save step sequence to `.halo/trajectories/GT-S<NNN>.json`. Structure:

```json
{
  "cycle": <NNN>,
  "steps": ["plan", "test_write", "implement", "test_pass", "verify", "build", "deploy"],
  "evidence": ["GREEN_TEST", "FILE_DIFF", "DEPLOY_OK"],
  "verdict": "APPROVED"
}
```

### Step 14: Six-Dimension Self-Score
Score toolkit: `scripts/halo-score.sh`
Saves to `.halo/scores/S<NNN>.json` with `warm_start_directive` field.
