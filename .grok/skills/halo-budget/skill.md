---
name: halo-budget
description: Pre-cycle economic gate. Checks spend trajectory, circuit breaker thresholds, cost escalation, Denial-of-Wallet signals. Returns ALLOW/DEGRADE/PAUSE verdict. Runs BEFORE every build cycle — no exceptions.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["model"]
model: grok-build
---

# Halo Budget — Economic Circuit Breaker

**Run as:** `grok spawn 1 --skill halo-budget` (pre-cycle, read-only, must be FAST)
**Purpose:** Deterministic economic gate. No LLM calls — pure arithmetic. If the numbers say RED, the loop stops.
**Latency target:** < 2 seconds. This gate runs before EVERY cycle.

## /goal Checklist

- [ ] Read halo-budget.md for current thresholds
- [ ] Compute running token total for today
- [ ] Compute 3-cycle moving average token cost
- [ ] Count cycles today vs daily cap
- [ ] Check cost escalation (3-cycle avg trending up >10%?)
- [ ] Check verifier rejection ratio (last 5 stories)
- [ ] Count cycles since last deploy (≥ 5 = PAUSE)
- [ ] Check same-story retry count (> 3 = escalate)
- [ ] Return verdict: {allowed: bool, level: "ALLOW"|"DEGRADE"|"PAUSE", signals: []}

---

## Step 1: Load State

```bash
#!/bin/bash
# Load config
source .halo/state.json 2>/dev/null || true

# Load budget config
DAILY_CAP=$(grep "Current level" halo-budget.md | grep -oP 'L\d')
CYCLE_CAP=$(grep "Max cycles per day" HALO.md | grep -oP '\d+')

echo "Config: level=$DAILY_CAP, cycle_cap=$CYCLE_CAP"
```

---

## Step 2: Compute Running Total

```bash
#!/bin/bash
TODAY=$(date +%Y-%m-%d)

# Sum tokens from today's run log
if [ -f .halo/run-log.jsonl ]; then
  DAILY_TOKENS=$(grep "$TODAY" .halo/run-log.jsonl | jq -s 'map(.tokens) | add // 0')
  TODAY_CYCLES=$(grep "$TODAY" .halo/run-log.jsonl | wc -l)
else
  DAILY_TOKENS=0
  TODAY_CYCLES=0
fi

# Load score index for 3-cycle average
if [ -f .halo/scores/index.json ]; then
  LAST3=$(jq '.cycles[-3:] | map(.estimated_tokens // 0)' .halo/scores/index.json)
  CYCLE3_AVG=$(echo "$LAST3" | jq 'add / length // 0')
else
  CYCLE3_AVG=0
fi

echo "Daily tokens: $DAILY_TOKENS"
echo "Today cycles: $TODAY_CYCLES"
echo "3-cycle avg tokens: $CYCLE3_AVG"
```

---

## Step 3: Signal Evaluation

Run the full gate logic:

```bash
#!/bin/bash
SIGNALS="[]"
ALLOWED=true
LEVEL="ALLOW"

# ─── Signal 1: Daily Token Cap ───
CAP_VALUE=$(case "$DAILY_CAP" in
  L1) echo "100000";;
  L2) echo "2000000";;
  L3) echo "5000000";;
  *)   echo "2000000";;
esac)

if [ "$DAILY_TOKENS" -gt "$CAP_VALUE" ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "DAILY_CAP_EXCEEDED", "severity": "RED", "detail": "Daily tokens '"$DAILY_TOKENS"' > cap '"$CAP_VALUE"'"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi

# ─── Signal 2: Cycle Cap ───
if [ "$TODAY_CYCLES" -ge "$CYCLE_CAP" ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "CYCLE_CAP_REACHED", "severity": "RED", "detail": "Cycles today '"$TODAY_CYCLES"' >= cap '"$CYCLE_CAP"'"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi

# ─── Signal 3: Denial-of-Wallet ───
# 2x normal cost for 3 consecutive cycles without deploy
DEPLOYS_SINCE=$(jq '.cycles_since_last_deploy // 999' .halo/state.json 2>/dev/null || echo 0)
NORMAL_COST=190000  # from halo-budget.md

if [ "$(echo "$CYCLE3_AVG > $((NORMAL_COST * 2))" | bc -l)" = "1" ] && [ "$DEPLOYS_SINCE" -ge 3 ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "DENIAL_OF_WALLET", "severity": "RED", "detail": "3-cycle avg '"$CYCLE3_AVG"' > 2x normal '"$((NORMAL_COST * 2))"', '"$DEPLOYS_SINCE"' cycles since last deploy"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi

# ─── Signal 4: Cost Escalation ───
# 3-cycle avg trending up >10%
PREV_AVG=$(echo "$LAST3" | jq '.[:2] | add / length // 0')
if [ "$CYCLE3_AVG" != "0" ] && [ "$PREV_AVG" != "0" ]; then
  ESCALATION=$(echo "scale=2; ($CYCLE3_AVG - $PREV_AVG) / $PREV_AVG * 100" | bc -l)
  if [ "$(echo "$ESCALATION > 10" | bc -l)" = "1" ]; then
    SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "COST_ESCALATION", "severity": "YELLOW", "detail": "3-cycle cost trending up '"$ESCALATION"'%"}]')
    if [ "$LEVEL" = "ALLOW" ]; then
      LEVEL="DEGRADE"
    fi
  fi
fi

# ─── Signal 5: No-Deploy Stretch ───
if [ "$DEPLOYS_SINCE" -ge 5 ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "NO_DEPLOY_STRETCH", "severity": "RED", "detail": "'"$DEPLOYS_SINCE"' cycles since last deploy"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi

# ─── Signal 6: Verifier Rejection Rate ───
REJECTION_COUNT=$(jq '.cycles[-5:] | map(select(.verdict == "REJECTED" or .verdict == "NEEDS_REVISION")) | length' .halo/scores/index.json 2>/dev/null || echo 0)
if [ "$REJECTION_COUNT" -ge 4 ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "VERIFIER_REJECTION_SURGE", "severity": "RED", "detail": "'"$REJECTION_COUNT"'/5 last stories rejected"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi

# ─── Signal 7: Same-Story Retry Limit ───
CURRENT_STORY=$(jq -r '.current_story // "S000"' .halo/state.json)
RETRY_COUNT=$(grep -c "$CURRENT_STORY" .halo/run-log.jsonl 2>/dev/null || echo 0)
if [ "$RETRY_COUNT" -gt 3 ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "STORY_RETRY_EXHAUSTED", "severity": "RED", "detail": "'"$CURRENT_STORY"' attempted '"$RETRY_COUNT"' times"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi

# ─── Signal 8: Per-Cycle Soft Warning ───
SOFT_LIMIT=$((NORMAL_COST * 120 / 100))
if [ "$LAST_CYCLE_COST" -gt "$SOFT_LIMIT" ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "CYCLE_COST_WARNING", "severity": "YELLOW", "detail": "Last cycle '"$LAST_CYCLE_COST"' tokens > 120% of normal '"$SOFT_LIMIT"'"}]')
fi

# ─── Signal 9: Per-Cycle Hard Limit ───
HARD_LIMIT=$((NORMAL_COST * 150 / 100))
if [ "$LAST_CYCLE_COST" -gt "$HARD_LIMIT" ]; then
  SIGNALS=$(echo "$SIGNALS" | jq '. + [{"signal": "CYCLE_COST_BREACH", "severity": "RED", "detail": "Last cycle '"$LAST_CYCLE_COST"' > 150% of normal '"$HARD_LIMIT"'"}]')
  ALLOWED=false
  LEVEL="PAUSE"
fi
```

---

## Step 4: Return Verdict

```bash
jq -n \
  --argjson allowed "$ALLOWED" \
  --arg level "$LEVEL" \
  --argjson signals "$SIGNALS" \
  --arg daily_tokens "$DAILY_TOKENS" \
  --arg cycle3_avg "$CYCLE3_AVG" \
  --arg today_cycles "$TODAY_CYCLES" \
  --arg deploys_since "$DEPLOYS_SINCE" \
  '{
    cycle: "$CYCLE",
    timestamp: "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    allowed: $allowed,
    level: $level,
    daily_total: $daily_tokens,
    daily_cap: "$CAP_VALUE",
    three_cycle_avg: $cycle3_avg,
    cycles_today: $today_cycles,
    cycles_since_deploy: $deploys_since,
    signals: $signals,
    recommendation: (if $level == "PAUSE" then "Halt all loops. Escalate to human."
                    elif $level == "DEGRADE" then "Reduce model tier, disable parallel subagents, flag outputs as low-confidence."
                    else "Proceed. All economic signals green.")
  }' > .halo/budget/gate-result-$(date +%Y%m%d-%H%M%S).json
```

---

## Signal Severity Quick Reference

| Signal | Threshold | Severity | Action |
|--------|-----------|----------|--------|
| Daily cap exceeded | > level cap | RED | **PAUSE** |
| Cycle cap reached | ≥ daily max | RED | **PAUSE** |
| Denial-of-Wallet | 2× cost, 3 cycles, no deploy | RED | **PAUSE** |
| Cost escalation | >10% over 3 cycles | YELLOW | **DEGRADE** |
| No deploy stretch | ≥ 5 cycles | RED | **PAUSE** |
| Verifier rejection surge | ≥ 4/5 rejected | RED | **PAUSE** |
| Story retry exhausted | > 3 attempts | RED | **PAUSE** |
| Cycle cost warning | >120% normal | YELLOW | FLAG |
| Cycle cost breach | >150% normal | RED | **PAUSE** |

---

## DEGRADE Mode Actions

When `LEVEL=DEGRADE`:

1. **Model tier downgrade**: Switch from `grok-heavy` to `grok-build` for next cycle
2. **Parallelism reduction**: Max 1 parallel subagent instead of 2
3. **Output flagging**: Mark all outputs with `[LOW-CONFIDENCE — DEGRADED MODE]`
4. **Escalation queue**: All state-changing actions require human approval

---

## Integration

```bash
# Called by halo-build Step 0a
grok spawn 1 --skill halo-budget --worktree ".halo/worktrees/budget-S<NNN>" \
  "Pre-cycle economic gate. Return verdict JSON."

# If allowed=false → runner logs to STATE.md Escalations and PAUSES
# If level=degrade → runner downgrades model tier and flags outputs
# If allowed=true → runner proceeds to Step 0b
```
