---
name: halo-golden-trajectory
description: Records step sequences of successful cycles as auditable evidence. Detects drift in future cycles. Compares against historical golden trajectories. Archives and indexes trajectories for replay/recovery.
allowed-tools: Read, Write, Shell
triggers: ["model"]
model: grok-build
---

# Halo Golden Trajectory — Step Recording & Drift Detection

**Purpose**: Every APPROVED+DEPLOYED cycle records its exact step sequence. These become the auditable truth against which future cycles are measured. Drift is an early warning.

## /goal Checklist

- [ ] Record full step sequence + timings + evidence manifest for current cycle
- [ ] Validate trajectory JSON schema
- [ ] Compare against last 3 golden trajectories (drift detection)
- [ ] If drift >30% → log to drift-log.json + instruct runner to PAUSE
- [ ] Archive to `.halo/trajectories/` with timestamp
- [ ] Update trajectory index
- [ ] Optional: Replay mode — execute recorded trajectory in dry-run

---

## Step 1: Record Trajectory

```bash
#!/bin/bash
CYCLE="S<NNN>"
TRAJECTORY=".halo/trajectories/GT-${CYCLE}.json"

# Build trajectory from cycle evidence
jq -n \
  --arg cycle "$CYCLE" \
  --arg story "$(jq -r '.current_story' .halo/state.json)" \
  --arg timestamp "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg commit "$(git rev-parse HEAD)" \
  --arg branch "$(git rev-parse --abbrev-ref HEAD)" \
  --arg verdict "$(jq -r '.verdict' .halo/evidence/verdict-${CYCLE}.json)" \
  --argjson score "$(jq '.weighted_score' .halo/scores/${CYCLE}.json)" \
  '{
    trajectory_id: "GT-'"$CYCLE"'",
    cycle: "'"$CYCLE"'",
    story: "'"$STORY"'",
    timestamp: "'"$TIMESTAMP"'",
    git: {
      commit: "'"$COMMIT"'",
      branch: "'"$BRANCH"'"
    },
    verdict: "'"$VERDICT"'",
    score: '"$SCORE"',
    steps: [],  # populated below
    evidence_manifest: [],
    environment: {
      model: "'"$MODEL"'",
      parallelism: '"$PARALLELISM"',
      worktrees: '"$WORKTREE_COUNT"'
    }
  }' > "$TRAJECTORY"
```

### Step Sequence Recording

Read from `.halo/run-log.jsonl` for this cycle:

```bash
STEP=0
while IFS= read -r line; do
  STEP=$((STEP + 1))
  PHASE=$(echo "$line" | jq -r '.phase')
  ACTION=$(echo "$line" | jq -r '.action')
  TOOL=$(echo "$line" | jq -r '.tool // "none"')
  DURATION=$(echo "$line" | jq -r '.duration_s // 0')
  EXIT=$(echo "$line" | jq -r '.exit_code // 0')
  ERROR=$(echo "$line" | jq -r '.error // ""')

  # Append step
  jq --argjson s "$STEP" --arg p "$PHASE" --arg a "$ACTION" \
     --arg t "$TOOL" --argjson d "$DURATION" --argjson e "$EXIT" \
     --arg err "$ERROR" \
     '.steps += [{
       step: $s,
       phase: $p,
       action: $a,
       tool: $t,
       duration_s: $d,
       exit_code: $e,
       error: $err
     }]' "$TRAJECTORY" > "${TRAJECTORY}.tmp" && mv "${TRAJECTORY}.tmp" "$TRAJECTORY"
done < <(grep "$CYCLE" .halo/run-log.jsonl)
```

### Evidence Manifest

```bash
# Attach evidence file listing
jq --argjson evidence "$(ls .halo/evidence/*-${CYCLE}.* 2>/dev/null | jq -R -s 'split("\n") | map(select(length>0))')" \
   '.evidence_manifest = $evidence' "$TRAJECTORY" > "${TRAJECTORY}.tmp" && mv "${TRAJECTORY}.tmp" "$TRAJECTORY"
```

---

## Step 2: Validate Schema

```bash
# Required fields check
REQUIRED_FIELDS="trajectory_id cycle story timestamp git.commit git.branch verdict steps evidence_manifest"
MISSING=0
for field in $REQUIRED_FIELDS; do
  if ! jq -e ".$field" "$TRAJECTORY" > /dev/null 2>&1; then
    echo "MISSING_FIELD: $field"
    MISSING=$((MISSING+1))
  fi
done

if [ "$MISSING" -gt 0 ]; then
  echo "VALIDATION_FAILED: $MISSING missing required fields"
  exit 1
fi

# Step count validation
STEP_COUNT=$(jq '.steps | length' "$TRAJECTORY")
if [ "$STEP_COUNT" -lt 5 ]; then
  echo "VALIDATION_WARN: Only $STEP_COUNT steps — unusually short trajectory"
fi
```

---

## Step 3: Drift Detection

```bash
#!/bin/bash
# Load last 3 golden trajectories
LAST3=$(ls -t .halo/trajectories/GT-*.json 2>/dev/null | grep -v "GT-${CYCLE}" | head -3)

if [ "$(echo "$LAST3" | wc -l)" -lt 3 ]; then
  echo "DRIFT_SKIP: Need 3+ golden trajectories for drift baseline (have $(echo $LAST3 | wc -w))"
  exit 0
fi

# Extract step phase sequences from current
CURRENT_PHASES=$(jq -r '.steps[] | "\(.phase):\(.action)"' "$TRAJECTORY" | tr '\n' '|')

# Compare against each golden
DRIFT_MAX=0
for GT in $LAST3; do
  GT_PHASES=$(jq -r '.steps[] | "\(.phase):\(.action)"' "$GT" | tr '\n' '|')

  # Compute similarity (simple Jaccard-like: shared phases / max length)
  SHARED=$(comm -12 <(echo "$CURRENT_PHASES" | tr '|' '\n' | sort) \
                     <(echo "$GT_PHASES" | tr '|' '\n' | sort) | wc -l)
  CURR_TOTAL=$(echo "$CURRENT_PHASES" | tr '|' '\n' | sort -u | wc -l)
  SIMILARITY=$(echo "scale=2; $SHARED / $CURR_TOTAL * 100" | bc -l)
  DRIFT=$(echo "scale=2; 100 - $SIMILARITY" | bc -l)

  if [ "$(echo "$DRIFT > $DRIFT_MAX" | bc -l)" = "1" ]; then
    DRIFT_MAX=$DRIFT
  fi
done

echo "DRIFT: ${DRIFT_MAX}% divergence from last 3 golden trajectories"
```

### Drift Decision

```bash
DRIFT_THRESHOLD=30

if [ "$(echo "$DRIFT_MAX > $DRIFT_THRESHOLD" | bc -l)" = "1" ]; then
  # Write drift log
  jq -n \
    --arg cycle "$CYCLE" \
    --arg timestamp "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --argjson drift "$DRIFT_MAX" \
    --arg threshold "$DRIFT_THRESHOLD" \
    --argjson baseline_cycles "$(echo "$LAST3" | jq -R -s 'split("\n") | map(select(length>0) | split("/")[-1])')" \
    '{
      drift_detected_at: $timestamp,
      cycle: $cycle,
      drift_pct: $drift,
      threshold: $threshold,
      baseline: $baseline_cycles,
      action: "PAUSE"
    }' >> .halo/trajectories/drift-log.jsonl

  echo "DRIFT_ALERT: ${DRIFT_MAX}% divergence — instruct runner to PAUSE"
  exit 2  # Signal PAUSE to runner
fi
```

---

## Step 4: Archive & Index

```bash
# Update trajectory index
jq --arg cycle "$CYCLE" --argjson score "$SCORE" \
   --arg timestamp "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
   --arg verdict "$VERDICT" \
   '. + {($cycle): {
     timestamp: $timestamp,
     score: $score,
     verdict: $verdict,
     step_count: '"$STEP_COUNT"',
     evidence_count: '"$EVIDENCE_COUNT"'
   }}' .halo/trajectories/index.json > .halo/trajectories/index.json.tmp \
   && mv .halo/trajectories/index.json.tmp .halo/trajectories/index.json

# Archive if > 100 trajectories
TRAJ_COUNT=$(ls .halo/trajectories/GT-*.json | wc -l)
if [ "$TRAJ_COUNT" -gt 100 ]; then
  mkdir -p .halo/trajectories/archive/
  ls -t .halo/trajectories/GT-*.json | tail -n +101 | xargs -I{} mv {} .halo/trajectories/archive/
  echo "ARCHIVED: $(ls .halo/trajectories/archive/ | wc -l) trajectories moved to archive"
fi
```

---

## Step 5: Trajectory Replay (Optional)

```bash
# Dry-run replay: execute recorded trajectory steps in sequence
# WITHOUT making actual code changes — verify the path is still valid
echo "REPLAY MODE: Verifying trajectory $CYCLE is still executable..."

jq -r '.steps[] | "echo DRY-RUN: \(.step) \(.phase):\(.action) [\(.tool)] (\(.duration_s)s)"' "$TRAJECTORY" | bash

# If all steps still valid → trajectory is current
# If steps fail → trajectory is stale, mark for re-evaluation
```

---

## Drift Categories

| Drift % | Category | Action |
|---------|----------|--------|
| 0–10% | **Normal variance** | No action — paths naturally shift |
| 10–20% | **Minor drift** | Log in critique — mention in warm-start |
| 20–30% | **Significant drift** | Flag in triage — human review recommended |
| 30%+ | **Critical drift** | **PAUSE** — trajectory diverged from proven path |

---

## Integration

Called by `halo-build` Step 14:

```bash
grok spawn 1 \
  --skill halo-golden-trajectory \
  "record: write .halo/trajectories/GT-S<NNN>.json for cycle S<NNN>"
```

Called by `halo-build` Step 0d (drift check before cycle):

```bash
grok spawn 1 \
  --skill halo-golden-trajectory \
  "drift-check: compare step sequence of upcoming cycle vs last 3 golden trajectories."
```
