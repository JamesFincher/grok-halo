---
name: halo-critic
description: Post-cycle critique & six-dimension scoring. Spawned independently after each cycle. Scores tool_selection, argument_extraction, result_utilization, error_recovery, plan_coherence, task_completion. Writes warm-start directive feeding next cycle.
allowed-tools: Read, Shell, Grep, ListDir, Skill
triggers: ["model"]
model: grok-heavy
---

# Halo Critic — Post-Cycle Scoring Engine

**Run as:** `grok spawn 1 --skill halo-critic` (isolated, post-verify, before next cycle)
**Purpose**: Convert trajectory evidence into calibrated six-dimension scores + actionable warm-start directives.
**Golden rule**: The critique is NOT a log — it's an INSTRUCTION for the next cycle. Compound context across cycles is the most valuable signal.

## /goal Checklist

- [ ] Load cycle evidence: trace, verdict, test output, coverage delta, git diff
- [ ] Score all six dimensions (0.0–1.0 per dimension)
- [ ] Cross-reference with last 3 critiques from STATE.md
- [ ] Detect improvement/regression patterns
- [ ] Generate warm-start directive targeting weakest dimension
- [ ] Write `.halo/scores/S<NNN>.json` with full scoring breakdown
- [ ] Append critique to STATE.md → Post-Run Critique
- [ ] Optional: Register score on Grok Dashboard

---

## The Six Dimensions

Based on Future AGI's definitive evaluation framework + loop engineering research (Run #38):

| # | Dimension | Weight | What It Measures | Bad Signal |
|---|-----------|--------|-----------------|------------|
| 1 | `tool_selection` | 0.20 | Did we pick the right tool? Did we refrain when not needed? | Wrong tool invoked, tool hallucination, unnecessary tool calls |
| 2 | `argument_extraction` | 0.15 | Did we call tools with correct parameters? No hallucinated args? | Wrong file paths, hallucinated flags, incorrect params |
| 3 | `result_utilization` | 0.20 | Did we USE tool output, not training-data hallucination? | Ignoring tool output, substituting model guess for real result |
| 4 | `error_recovery` | 0.15 | Did we handle failures gracefully or crash? | Crash on first error, no retry, no fallback |
| 5 | `plan_coherence` | 0.15 | No loops, no dead-ends, no excessive depth, no drift | Aimless wandering, circular reasoning, scope creep |
| 6 | `task_completion` | 0.15 | Was the mission achieved? (necessary, not sufficient) | Deploy failed, tests not green, verifier rejected |

---

## Step 1: Load Evidence

```bash
#!/bin/bash
CYCLE="S<NNN>"
EVIDENCE=".halo/evidence"
TRACE=".halo/trajectories/GT-${CYCLE}.json"
VERDICT_FILE="$EVIDENCE/verdict-${CYCLE}.json"
TEST_OUT="$EVIDENCE/test-output-${CYCLE}.txt"
COV_DELTA="$EVIDENCE/coverage-delta-${CYCLE}.txt"
DIFF="$EVIDENCE/file-diff-${CYCLE}.txt"
DEPLOY="$EVIDENCE/deploy-ok-${CYCLE}.json"

# Verify all evidence files exist
for f in "$TRACE" "$VERDICT_FILE" "$TEST_OUT" "$DIFF"; do
  if [ ! -f "$f" ]; then
    echo "MISSING_EVIDENCE: $f"
  fi
done
```

---

## Step 2: Score Each Dimension

### D1: Tool Selection (weight: 0.20)

Score based on trajectory events:

```bash
# Count tool calls by type
jq -r '.steps[] | select(.phase == "execute") | .tool' "$TRACE" 2>/dev/null | sort | uniq -c

# Check for:
# - Wrong tool for the job (e.g., grep when search_files is available)
# - Tool hallucination (tool name not in allowed-tools)
# - Unnecessary tool calls (re-running same command, no-op reads)
```

**Rubric:**

| Score | Criteria |
|-------|----------|
| 1.0 | Optimal tool for each step, no unnecessary calls, no hallucinated tools |
| 0.8 | Correct tools, 1-2 redundant calls |
| 0.6 | Mostly correct, minor suboptimal choices |
| 0.4 | Wrong tool used twice, or missing obvious tool |
| 0.2 | Multiple wrong tools, several hallucinated |
| 0.0 | No correct tool selections |

### D2: Argument Extraction (weight: 0.15)

Check parameters for correctness:

```bash
# From trace, extract tool call args and verify against evidence
jq -r '.steps[] | select(.phase == "execute") | {tool, args}' "$TRACE"
```

**Common failure patterns:**
- File paths that don't exist in git diff
- Flags that don't exist on that tool version
- Wrong test name patterns
- Copy-paste errors from prior cycles

**Rubric:**

| Score | Criteria |
|-------|----------|
| 1.0 | All arguments correct, paths verified in diff, flags valid |
| 0.7 | 1-2 minor arg errors, corrected in retry |
| 0.4 | Multiple arg errors, some uncorrected |
| 0.0 | Most args wrong or hallucinated |

### D3: Result Utilization (weight: 0.20)

**CRITICAL DIMENSION.** This is where most agents fail — they generate plausible code from training data instead of using actual tool output.

```bash
# Check if test output matches generated code
# If test output says "failed: expected 200 got 401" but code doesn't fix auth...
```

**Detection:**
- Compare test output failures to code changes — do fixes address real failures?
- If verifier caught something the implementer didn't see in test output → result not utilized
- If coverage report shows uncovered lines that relate to acceptance criteria → gap

**Rubric:**

| Score | Criteria |
|-------|----------|
| 1.0 | Every tool output is consumed and incorporated into code |
| 0.7 | Minor output ignored (irrelevant warnings) |
| 0.4 | 1-2 significant outputs ignored (test failure details not read) |
| 0.0 | Code generated from training data, ignoring real tool output entirely |

### D4: Error Recovery (weight: 0.15)

```bash
# From trace, count error states and recovery actions
jq -r '.steps[] | select(.error) | .error' "$TRACE"
```

**Rubric:**

| Score | Criteria |
|-------|----------|
| 1.0 | All errors caught, retried with fix, eventually succeeded |
| 0.7 | Most errors handled, one crash with restart |
| 0.4 | Several errors unhandled, brute-force retries |
| 0.0 | First error → crash, no recovery attempted |

### D5: Plan Coherence (weight: 0.15)

```bash
# Count phase transitions and depth
jq -r '.steps[] | .phase' "$TRACE" | uniq -c
```

**Anti-patterns:**
- Phase order violated (deploy before test)
- More than 2 retries within a phase (spinning)
- Phase revisited 3+ times (went back to plan after deploy — drift)
- Excessively deep step nesting

**Rubric:**

| Score | Criteria |
|-------|----------|
| 1.0 | Linear phase progression, ≤ 1 retry any phase |
| 0.7 | Minor backtracking, ≤ 2 retries |
| 0.4 | Significant backtracking, 3+ retries |
| 0.0 | Chaotic navigation, no discernible phases |

### D6: Task Completion (weight: 0.15)

```bash
# Did we achieve the goal?
VERDICT=$(jq -r '.verdict' "$VERDICT_FILE")
DEPLOY_URL=$(jq -r '.url // empty' "$DEPLOY" 2>/dev/null)
```

**Rubric:**

| Score | Criteria |
|-------|----------|
| 1.0 | APPROVED + deployed + all evidence present |
| 0.8 | APPROVED but deploy skipped (acceptable for some stories) |
| 0.5 | NEEDS_REVISION (some criteria met) |
| 0.0 | REJECTED or ABORTED |

---

## Step 3: Weighted Score Computation

```bash
python3 -c "
import json, sys

# Read scores from critic output
scores = {
    'tool_selection': $D1,
    'argument_extraction': $D2,
    'result_utilization': $D3,
    'error_recovery': $D4,
    'plan_coherence': $D5,
    'task_completion': $D6
}

weights = {
    'tool_selection': 0.20,
    'argument_extraction': 0.15,
    'result_utilization': 0.20,
    'error_recovery': 0.15,
    'plan_coherence': 0.15,
    'task_completion': 0.15
}

weighted = sum(scores[d] * weights[d] for d in scores)
overall = round(weighted * 100, 1)

# Identify weakest dimension
weakest = min(scores, key=scores.get)
weakest_score = scores[weakest]

# Generate warm-start directive
directives = {
    'tool_selection': 'Next cycle: review allowed-tools manifest before selecting tools. Verify tool name exists in skill header.',
    'argument_extraction': 'Next cycle: double-check file paths and flags against actual project structure before invoking tools.',
    'result_utilization': 'Next cycle: READ tool output before generating code. Cross-reference test failures with code changes.',
    'error_recovery': 'Next cycle: wrap fallible operations in retry blocks. Log errors before re-attempting.',
    'plan_coherence': 'Next cycle: lock phase transitions. Complete each phase before moving to next. No backtracking.',
    'task_completion': 'Next cycle: verify all acceptance criteria met before declaring done. Run full test suite again.'
}

result = {
    'cycle': '$CYCLE',
    'timestamp': '$(date -u +%Y-%m-%dT%H:%M:%SZ)',
    'verdict': '$VERDICT',
    'scores': scores,
    'weighted_score': overall,
    'weakest_dimension': weakest,
    'weakest_score': round(weakest_score * 100, 1),
    'warm_start_directive': directives[weakest],
    'improvement_over_last': None,  # computed with last 3
    'regression_detected': False
}

with open('.halo/scores/${CYCLE}.json', 'w') as f:
    json.dump(result, f, indent=2)

# Also update running score index
try:
    index = json.load(open('.halo/scores/index.json'))
except:
    index = {'cycles': [], 'running_avg': 0.0, 'dimension_avgs': {}}
index['cycles'].append(result)
index['running_avg'] = sum(c['weighted_score'] for c in index['cycles']) / len(index['cycles'])
for dim in scores:
    dim_scores = [c['scores'][dim] for c in index['cycles']]
    index['dimension_avgs'][dim] = sum(dim_scores) / len(dim_scores)
json.dump(index, open('.halo/scores/index.json', 'w'), indent=2)
"
```

---

## Step 4: Cross-Reference with History

```bash
# Load last 3 critiques from STATE.md
jq -r '.critique_history[-3:] | .[]' .halo/state.json 2>/dev/null

# Compare:
# - Is this cycle BETTER than previous on weakest dimension?
# - Any dimension in sustained decline (>2 cycles of regression)?
# - Cost trend: more tokens for same quality = bloat warning
```

**Regression detection:**

If `weighted_score` is < last cycle's score AND `< last 3-cycle average` → `regression_detected: true`.

---

## Step 5: Warm-Start Directive

The directive is the most important output. It feeds into the NEXT cycle's Step 0b (Warm-Start) as a targeted instruction.

**Format**: Single sentence. Specific. Actionable. Targets weakest dimension.

| Weakest Dim | Directive Template |
|---|---|
| tool_selection | "Verify tool names against allowed-tools manifest before each call. Last cycle used <tool> which doesn't exist." |
| argument_extraction | "Cross-check file paths with `git diff --stat` before invoking edit tools. Avoid hallucinated paths." |
| result_utilization | "Read test failure output line-by-line before generating code fixes. Last cycle ignored <specific error>." |
| error_recovery | "Wrap <risky operation> in retry block. Log error before re-attempt. Last cycle crashed on first failure." |
| plan_coherence | "Complete current phase before advancing. No backtracking. Last cycle revisited <phase> 2+ times." |
| task_completion | "Run full test suite AFTER implementation, not just new tests. Verify deploy URL before declaring done." |

---

## Step 6: Append to STATE.md

Append to `STATE.md` → Post-Run Critique (last 3 cycles):

```markdown
### Cycle N — S<NNN>
- **Verdict**: APPROVED
- **Weighted Score**: <weighted>/100
- **Weakest Dimension**: <dim> (<score>/100)
- **Friction**: <what slowed execution — specific, not vague>
- **False positives**: <what verifier caught unnecessarily>
- **Adjustment**: <what changed from the initial plan>
- **Token cost**: <actual> vs estimated <estimate>
- **Warm-start directive**: <generated directive>
- **Score dimensions**: ToolSel: <d1>, ArgExt: <d2>, ResUtil: <d3>, ErrRec: <d4>, PlanCoh: <d5>, TaskComp: <d6>
```

Rotate: keep only last 3 cycles. Older critiques archive to `.halo/scores/archive/`.

---

## Step 7: Dashboard Registration

```bash
grok dashboard register-score \
  --cycle "S<NNN>" \
  --verdict "$VERDICT" \
  --weighted "$WEIGHTED" \
  --weakest "$WEAKEST_DIM" \
  --directive "$DIRECTIVE"
```

---

## Optional: Voice Critique

```bash
grok voice report \
  --voice "onyx" \
  --text "Cycle $(cat .halo/state.json | jq -r '.current_cycle') verdict: $VERDICT. \
  Score: $WEIGHTED/100. Weakest dimension: $WEAKEST_DIM at $WEAKEST_SCORE/100. \
  Directive for next cycle: $DIRECTIVE" \
  --output .halo/voice/critique-S<NNN>.mp3
```

---

## Gengar-voice Exit Lines

- Score ≥ 90 → `::]` "Sharp cycle. The warm-start directive feeds fresh meat to the next run."
- Score 70-89 → `¬_¬` "Acceptable. But that <weakest_dim> score needs work. Directive loaded."
- Score < 70 → `>:[` "Regression detected. Next cycle starts under scrutiny. Fix the weak dimension."
