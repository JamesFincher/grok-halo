---
name: halo-verify
description: Independent verification subagent. SPAWNED in an isolated worktree. Read-only. Runs Arena-mode parallel verification with consensus voting. Produces typed evidence certificates — never prose claims.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["model"]
model: grok-heavy
---

# Halo Verify — Independent Subagent Verifier

**Run as:** `grok spawn 2 --skills halo-verify --arena` (two verifiers, isolated worktrees, consensus vote)
**Read-only session** — no edit tools allowed.
**Evidence or it didn't happen.** Verdict gated on typed certificates, not prose claims.

## /goal Checklist

- [ ] Check acceptance criteria testability (weasel-word detection)
- [ ] For each criterion: implemented? tested? test ACTUALLY tests it?
- [ ] Collect & verify all 8 typed evidence certificates
- [ ] Multi-perspective review: functionality, security, edge cases
- [ ] Arena consensus: compare with parallel verifier
- [ ] Return verdict: APPROVED / NEEDS_REVISION / REJECTED

---

## Step 1: Testability Audit

For EACH acceptance criterion, verify four properties:

| Property | Test | BLOCK if |
|----------|------|----------|
| **Observable** | Concrete behavior, not subjective quality | "user-friendly", "intuitive", "modern" |
| **Binary-verifiable** | PASS/FAIL without human judgment | Requires "feel" or "aesthetic" judgment |
| **Test-mapped** | At least one test exercises this criterion directly | No test named or referencing this criterion |
| **Specific** | Exact values, thresholds, named components | "fast" (no threshold), "responsive" (undefined) |

**Weasel-word blocklist**: user-friendly, intuitive, modern, clean, fast (without ms/s threshold), performant (without metric), robust (without definition), seamless, smooth, reliable, scalable, flexible, good, nice, simple, easy

If ANY criterion is UNTESTABLE → **NEEDS_REVISION**. Do NOT proceed to code review. Write specific remediation: "Criterion 'fast login' needs a latency threshold: 'Login completes within 200ms at p95 under 1000 concurrent users.'"

---

## Step 2: Evidence Certificate Verification

Check `.halo/evidence/` for EACH required certificate. This is the **Physical Integrity Grounding** step — every check is deterministic, no LLM calls, no fuzzy matching.

### Certificate Verification Table

| # | Certificate | Deterministic Check | BLOCK if |
|---|-------------|-------------------|----------|
| 1 | `GREEN_TEST` | File exists + contains `exit_code=0` | MISSING or exit ≠ 0 |
| 2 | `COVERAGE_DELTA` | File exists, parse delta % | MISSING or delta < -10% |
| 3 | `FILE_DIFF` | git diff --stat non-empty | MISSING or contains denylist paths |
| 4 | `DEPLOY_OK` | File exists, URL present, `curl -o /dev/null -w '%{http_code}' | grep '200\|30[12]'` | MISSING or URL unreachable |
| 5 | `SMOKE_OK` | File exists + contains "200 OK" or "SMOKE_OK" | MISSING (screenshot unavailable is acceptable) |
| 6 | `VERIFIER_APPROVED` | Arena consensus: both verifiers agree, or debate re-vote | SPLIT after debate |
| 7 | `GOLDEN_TRAJECTORY` | File exists in `.halo/trajectories/GT-S<NNN>.json`, JSON valid | MISSING |
| 8 | `SCORE_RECORDED` | File exists in `.halo/scores/S<NNN>.json`, all 6 dims scored | MISSING or incomplete |

### Automated Evidence Collection

```bash
#!/bin/bash
CYCLE="S<NNN>"
EVIDENCE_DIR=".halo/evidence"
RESULTS=".halo/evidence/verification-results-${CYCLE}.json"

# 1. GREEN_TEST
if grep -q "exit_code=0" "$EVIDENCE_DIR/green-test-${CYCLE}.json" 2>/dev/null; then
  GREEN_TEST="PASS"
else
  GREEN_TEST="FAIL: missing or non-zero exit"
fi

# 2. COVERAGE_DELTA
if [ -f "$EVIDENCE_DIR/coverage-delta-${CYCLE}.txt" ]; then
  DELTA=$(grep -oP '(?<=COVERAGE_DELTA: )[+-]?\d+\.?\d*' "$EVIDENCE_DIR/coverage-delta-${CYCLE}.txt" || echo "DOWN")
  if echo "$DELTA" | grep -q '^-'; then
    COV_VAL=$(echo "$DELTA" | grep -oP '\d+\.?\d*')
    if awk "BEGIN {exit !($COV_VAL > 10)}"; then
      COVERAGE="FAIL: regression ${DELTA}% > 10%"
    else
      COVERAGE="WARN: ${DELTA}% (within threshold)"
    fi
  else
    COVERAGE="PASS: ${DELTA}%"
  fi
else
  COVERAGE="SKIP: no coverage tooling"
fi

# 3. FILE_DIFF
if [ -f "$EVIDENCE_DIR/file-diff-${CYCLE}.txt" ]; then
  if grep -qE 'auth/|payments/|secrets/|infra/|migrations/|\.env|credentials|secret' "$EVIDENCE_DIR/file-diff-${CYCLE}.txt"; then
    FILE_DIFF="FAIL: denylist path in diff"
  else
    FILE_DIFF="PASS"
  fi
else
  FILE_DIFF="FAIL: missing"
fi

# 4. DEPLOY_OK
if [ -f "$EVIDENCE_DIR/deploy-ok-${CYCLE}.json" ]; then
  URL=$(jq -r '.url // empty' "$EVIDENCE_DIR/deploy-ok-${CYCLE}.json" 2>/dev/null)
  if [ -n "$URL" ]; then
    HTTP=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$URL" 2>/dev/null || echo "000")
    if echo "$HTTP" | grep -qE '^(200|301|302)$'; then
      DEPLOY="PASS: $URL ($HTTP)"
    else
      DEPLOY="FAIL: $URL returned $HTTP"
    fi
  else
    DEPLOY="FAIL: no URL in DEPLOY_OK"
  fi
else
  DEPLOY="FAIL: missing"
fi

# 5. SMOKE_OK
if grep -q "SMOKE_OK" "$EVIDENCE_DIR/smoke-${CYCLE}.txt" 2>/dev/null; then
  SMOKE="PASS"
elif grep -q "SMOKE_FAIL" "$EVIDENCE_DIR/smoke-fail-${CYCLE}.txt" 2>/dev/null; then
  SMOKE="FAIL: smoke check failed"
else
  SMOKE="WARN: no smoke check (acceptable)"
fi

# 6. VERIFIER consensus (checked by Arena)
ASSERT_FILE="$EVIDENCE_DIR/verdict-${CYCLE}.json"
if [ -f "$ASSERT_FILE" ]; then
  VERDICT=$(jq -r '.verdict // "UNKNOWN"' "$ASSERT_FILE")
else
  VERDICT="PENDING"
fi

# 7. GOLDEN_TRAJECTORY
if [ -f ".halo/trajectories/GT-${CYCLE}.json" ]; then
  GT="PASS"
else
  GT="WARN: trajectory will be recorded post-verify"
fi

# 8. SCORE_RECORDED
if [ -f ".halo/scores/S<NNN>.json" ]; then
  SCORE="PASS: $(jq -r '.weighted_score' .halo/scores/S<NNN>.json)/100"
else
  SCORE="WARN: score will be recorded post-critic"
fi

# Compile results
jq -n --arg gt "$GREEN_TEST" --arg cov "$COVERAGE" --arg diff "$FILE_DIFF" \
      --arg dep "$DEPLOY" --arg smo "$SMOKE" --arg ver "$VERDICT" \
      --arg traj "$GT" --arg scr "$SCORE" '{
  cycle: "$CYCLE",
  evidence_status: {
    GREEN_TEST: $gt,
    COVERAGE_DELTA: $cov,
    FILE_DIFF: $diff,
    DEPLOY_OK: $dep,
    SMOKE_OK: $smo,
    VERIFIER_APPROVED: $ver,
    GOLDEN_TRAJECTORY: $traj,
    SCORE_RECORDED: $scr
  }
}' > "$RESULTS"

echo "Evidence verification complete: $RESULTS"
```

---

## Step 3: Multi-Perspective Review

Review the implementation from four angles — each as a distinct `grok` perspective call:

### 3a. Functionality (`grok perspective functional`)

- Does each acceptance criterion actually pass?
- Read tests, verify coverage maps to criteria
- Check edge cases: null inputs, empty states, large inputs

### 3b. Security (`grok perspective security`)

- Any exposed credentials in diff?
- Unvalidated input?
- Denylist path hits?
- Auth required but missing?

### 3c. Edge Cases (`grok perspective edge-cases`)

- Null inputs handled?
- Empty states handled?
- Concurrent access safe?
- Rate limits respected?
- Error states handled gracefully?

### 3d. Regression Check (`grok perspective regression`)

- Do existing tests still pass?
- Coverage delta within bounds?
- Any lint/type-check regressions?

```bash
# Run existing test suite to confirm no regressions
FULL_TEST_CMD=$(jq -r '.project.test_command' .halo/state.json)
$FULL_TEST_CMD 2>&1 | grep -c "FAIL"
# If > 0 failures not in new story scope → NEEDS_REVISION
```

---

## Step 4: Arena Consensus

If running in Arena mode (spawned in parallel with another verifier):

```bash
# Read parallel verifier's verdict
cat .halo/evidence/verdict-S<NNN>-B.json  # other verifier
# Compare to own verdict
diff <(jq -S . .halo/evidence/verdict-S<NNN>-A.json) \
     <(jq -S . .halo/evidence/verdict-S<NNN>-B.json)
```

**Consensus rules:**

| V1 | V2 | Result |
|----|----|--------|
| APPROVED | APPROVED | **CONSENSUS: APPROVED** |
| APPROVED | NEEDS_REVISION | **ARENA DEBATE** → re-vote after critique exchange |
| NEEDS_REVISION | NEEDS_REVISION | **CONSENSUS: NEEDS_REVISION** |
| REJECTED | ANY | **REJECTED** (any rejection overrides) |

Arena debate format (`.halo/arena/debate-S<NNN>.jsonl`):

```json
{"verifier": "A", "critique": "<specific issue>", "criterion": "<which>", "suggested_fix": "<fix>"}
{"verifier": "B", "critique": "<counter or agreement>", "criterion": "<which>", "suggested_fix": "<fix>"}
```

---

## Step 5: Return Verdict

Write to `.halo/evidence/verdict-S<NNN>.json`:

```json
{
  "cycle": "S<NNN>",
  "timestamp": "ISO8601",
  "criterion_check": {
    "passed": 3,
    "failed": 0,
    "untestable": 0,
    "weasel_words_found": []
  },
  "evidence_status": {
    "GREEN_TEST": "verified",
    "COVERAGE_DELTA": "verified",
    "FILE_DIFF": "verified",
    "DEPLOY_OK": "verified",
    "SMOKE_OK": "verified",
    "VERIFIER_APPROVED": "pending_arena",
    "GOLDEN_TRAJECTORY": "pending_record",
    "SCORE_RECORDED": "pending_critic"
  },
  "review_findings": {
    "functionality": [],
    "security": [],
    "edge_cases": [],
    "regression": []
  },
  "verdict": "APPROVED",
  "warm_start_directive": "Focus on argument extraction precision — tool calls in test setup had optional params omitted."
}
```

**Verdict semantics:**

- **APPROVED** — All criteria testable + all evidence present + all reviews clean
- **NEEDS_REVISION** — Fixable issues found (untestable criteria, missing evidence, minor edge case gaps)
- **REJECTED** — Systemic failure (denylist paths modified, tests deleted, security breach, no evidence whatsoever)

---

## Integration with Grok Dashboard

```bash
# Register this cycle's verification status on the Agent Dashboard
grok dashboard register-verification \
  --cycle "S<NNN>" \
  --verdict "APPROVED" \
  --evidence-count 8 \
  --score "$(cat .halo/scores/S<NNN>.json | jq -r '.weighted_score')"
```

---

## Gengar-voice Exit Lines (optional, one per verdict)

- APPROVED → `::]` "Evidence holds. Ship it."
- NEEDS_REVISION → `¬_¬` "Close. Fix the untestable criteria and try again."
- REJECTED → `>:[` "Denylist hit. Hard stop. Escalate."
