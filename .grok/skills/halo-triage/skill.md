---
name: halo-triage
description: Daily health report — failure scan, pending stories, budget status, evidence vault integrity, degradation detection. Quick read-only check. No building.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["user", "cron"]
model: grok-build
---

# Halo Triage — Daily Health Report

**Purpose**: Fast situational awareness. Run manually or as cron. Pure read-only.
**Target latency**: < 5 seconds.

## /goal Checklist

- [ ] Scan for failures since last triage
- [ ] Report pending stories & backlog health
- [ ] Check budget status (daily spend, trajectory)
- [ ] Verify evidence vault completeness
- [ ] Detect degradation patterns (score decline, cost creep, rejection surge)
- [ ] Deliver structured report
- [ ] Optional: Register on Dashboard

---

## Step 1: Failure Scan

```bash
#!/bin/bash
TRIAGE_DIR=".halo/triage"
mkdir -p "$TRIAGE_DIR"
REPORT="$TRIAGE_DIR/triage-$(date +%Y%m%d-%H%M).md"

# Recent failures
echo "## Failures (last 24h)" > "$REPORT"

# From run log
if [ -f .halo/run-log.jsonl ]; then
  TODAY=$(date +%Y-%m-%d)
  FAILS=$(grep "$TODAY" .halo/run-log.jsonl | jq -r 'select(.verdict == "REJECTED" or .verdict == "NEEDS_REVISION") | "  - \(.cycle): \(.verdict) — \(.story_id)"')
  if [ -n "$FAILS" ]; then
    echo "$FAILS" >> "$REPORT"
  else
    echo "  - No failures since last triage" >> "$REPORT"
  fi
fi

# Pending escalations
echo "" >> "$REPORT"
echo "## Escalations" >> "$REPORT"
if [ -f STATE.md ]; then
  grep -A 2 "ESC-" STATE.md | grep -v "^--$" >> "$REPORT" 2>/dev/null || echo "  - No pending escalations" >> "$REPORT"
fi
```

---

## Step 2: Backlog Health

```bash
echo "" >> "$REPORT"
echo "## Backlog" >> "$REPORT"

# Parse STATE.md story summary table
grep -A 10 "Story Status Summary" STATE.md | grep "|" | tail -8 >> "$REPORT" 2>/dev/null

# Backlog health signals
PENDING=$(grep "Pending" <<< "$STORY_SUMMARY" | grep -oP '\d+' | head -1)
IN_PROGRESS=$(grep "In Progress" <<< "$STORY_SUMMARY" | grep -oP '\d+' | head -1)
BLOCKED=$(grep "Blocked" <<< "$STORY_SUMMARY" | grep -oP '\d+' | head -1)

echo "" >> "$REPORT"
echo "### Backlog Health" >> "$REPORT"
if [ "$PENDING" -eq 0 ] && [ "$IN_PROGRESS" -eq 0 ]; then
  echo "- ⚠️  **EMPTY BACKLOG** — run halo-init to generate stories" >> "$REPORT"
elif [ "$BLOCKED" -gt 3 ]; then
  echo "- ⚠️  **HIGH BLOCKAGE**: $BLOCKED stories blocked — review escalations" >> "$REPORT"
else
  echo "- ✓ Backlog healthy: $PENDING pending, $IN_PROGRESS active, $BLOCKED blocked" >> "$REPORT"
fi
```

---

## Step 3: Budget Status

```bash
echo "" >> "$REPORT"
echo "## Budget" >> "$REPORT"

# Latest budget gate result
LATEST_BUDGET=$(ls -t .halo/budget/gate-result-*.json 2>/dev/null | head -1)
if [ -f "$LATEST_BUDGET" ]; then
  LEVEL=$(jq -r '.level' "$LATEST_BUDGET")
  DAILY=$(jq -r '.daily_total' "$LATEST_BUDGET")
  CAP=$(jq -r '.daily_cap' "$LATEST_BUDGET")
  AVG=$(jq -r '.three_cycle_avg' "$LATEST_BUDGET")
  SIGNAL_COUNT=$(jq '.signals | length' "$LATEST_BUDGET")

  echo "- **Gate Level**: $LEVEL" >> "$REPORT"
  echo "- **Daily spend**: $DAILY / $CAP" >> "$REPORT"
  echo "- **3-cycle avg**: $AVG" >> "$REPORT"
  echo "- **Active signals**: $SIGNAL_COUNT" >> "$REPORT"

  case "$LEVEL" in
    PAUSE)   echo "- 🔴 **CIRCUIT BREAKER TRIPPED** — all loops paused" >> "$REPORT" ;;
    DEGRADE) echo "- 🟡 **DEGRADED MODE** — reduced capability" >> "$REPORT" ;;
    ALLOW)   echo "- 🟢 **ALL GREEN** — proceeding normally" >> "$REPORT" ;;
  esac
fi

# Running score index
if [ -f .halo/scores/index.json ]; then
  RUNNING_AVG=$(jq -r '.running_avg' .halo/scores/index.json 2>/dev/null || echo "N/A")
  echo "- **Running score average**: $RUNNING_AVG/100" >> "$REPORT"
fi
```

---

## Step 4: Evidence Vault Integrity

```bash
echo "" >> "$REPORT"
echo "## Evidence Vault" >> "$REPORT"

EVIDENCE_COUNT=$(ls .halo/evidence/*.txt .halo/evidence/*.json 2>/dev/null | wc -l)
EVIDENCE_SIZE=$(du -sh .halo/evidence/ 2>/dev/null | awk '{print $1}')

echo "- **Total certificates**: $EVIDENCE_COUNT" >> "$REPORT"
echo "- **Vault size**: $EVIDENCE_SIZE" >> "$REPORT"

# Last cycle evidence completeness
LAST_CYCLE=$(jq -r '.current_cycle // "NONE"' .halo/state.json 2>/dev/null)
if [ "$LAST_CYCLE" != "NONE" ]; then
  MISSING=0
  for cert in green-test cover-delta file-diff deploy-ok smoke verdict; do
    if [ ! -f ".halo/evidence/${cert}-${LAST_CYCLE}."* ]; then
      MISSING=$((MISSING+1))
    fi
  done
  if [ "$MISSING" -gt 0 ]; then
    echo "- ⚠️  Last cycle ($LAST_CYCLE): $MISSING certificates missing" >> "$REPORT"
  else
    echo "- ✓ Last cycle ($LAST_CYCLE): all certificates present" >> "$REPORT"
  fi
fi
```

---

## Step 5: Degradation Detection

```bash
echo "" >> "$REPORT"
echo "## Degradation Signals" >> "$REPORT"

if [ -f .halo/scores/index.json ]; then
  LAST3=$(jq '.cycles[-3:]' .halo/scores/index.json)
  FIRST=$(echo "$LAST3" | jq '.[0].weighted_score // 0')
  LAST=$(echo "$LAST3" | jq '.[-1].weighted_score // 0')

  if [ "$(echo "$LAST < $FIRST" | bc -l)" = "1" ]; then
    DROP=$(echo "($FIRST - $LAST)" | bc -l)
    echo "- 📉 **Score decline**: ${DROP}pts over last 3 cycles ($FIRST → $LAST)" >> "$REPORT"
  fi

  # Dimension-level decline
  for dim in tool_selection argument_utilization result_utilization error_recovery plan_coherence task_completion; do
    FIRST_DIM=$(echo "$LAST3" | jq ".[0].scores.$dim // 0")
    LAST_DIM=$(echo "$LAST3" | jq ".[-1].scores.$dim // 0")
    if [ "$(echo "$LAST_DIM < $FIRST_DIM - 0.2" | bc -l)" ]; then
      echo "- ⚠️  **$dim** declining: $FIRST_DIM → $LAST_DIM" >> "$REPORT"
    fi
  done
fi
```

---

## Step 6: Recommendations

```bash
echo "" >> "$REPORT"
echo "## Recommendations" >> "$REPORT"
echo "" >> "$REPORT"

# Always generate at least these
echo "- [ ] Review pending backlog — $(echo "$PENDING") stories waiting" >> "$REPORT"
echo "- [ ] Check budget if approaching limits (< 20% remaining)" >> "$REPORT"

# Conditional recommendations
if [ "$BLOCKED" -gt 0 ]; then
  echo "- [ ] **ACTION REQUIRED**: Address $BLOCKED blocked stories" >> "$REPORT"
fi

if [ "$EVIDENCE_COUNT" -gt 500 ]; then
  echo "- [ ] Evidence vault large — consider archiving old certificates" >> "$REPORT"
fi

# Export report path
echo "" >> "$REPORT"
echo "---" >> "$REPORT"
echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ) | Grok-Halo Triage Engine" >> "$REPORT"
echo "Report: $REPORT"

# Deliver to stdout
cat "$REPORT"
```

---

## Step 7: Dashboard Registration

```bash
grok dashboard register-triage \
  --report "$REPORT" \
  --backlog-pending "$PENDING" \
  --budget-level "$LEVEL" \
  --score-avg "$RUNNING_AVG" \
  --evidence-count "$EVIDENCE_COUNT"
```

---

## Optional: Voice Briefing

```bash
grok voice report \
  --voice "nova" \
  --text "Triage report for $(date +%Y-%m-%d). \
  Budget: $LEVEL. $DAILY / $CAP tokens used. \
  Backlog: $PENDING pending, $BLOCKED blocked. \
  Running score average: $RUNNING_AVG/100. \
  $(if [ "$LEVEL" = "PAUSE" ]; then echo 'ATTENTION: circuit breaker tripped.'; fi)" \
  --output .halo/voice/triage-$(date +%Y%m%d).mp3
```
