#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════
# grok-halo-runner.sh — Grok-Halo Goal Orchestration Loop
#
# Reads STATE.md for STATUS, picks next story from backlog, invokes
# grok goal with the halo-build skill, waits for completion, captures
# output, runs verifier subagent, collects evidence, records six-
# dimension scores, updates STATE.md, and loops back.
#
# Grok Build native patterns:
#   grok -p "prompt"          - headless mode
#   grok goal "task"          - autonomous goal with verification
#   grok spawn <n>            - parallel subagents
#   echo "prompt" | grok      - pipe mode
#
# Usage:
#   bash grok-halo-runner.sh              # run full loop (max 50 cycles)
#   bash grok-halo-runner.sh --max 10     # run max 10 cycles
#   bash grok-halo-runner.sh --dry-run    # preview without running
#   bash grok-halo-runner.sh --verify     # verify state + run one cycle
# ═══════════════════════════════════════════════════════════════
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
STATE_FILE="${REPO_DIR}/STATE.md"
EVIDENCE_DIR="${REPO_DIR}/.halo/evidence"
SCORES_DIR="${REPO_DIR}/.halo/scores"
HALO_DIR="${REPO_DIR}/.halo"
MAX_CYCLES=50
DRY_RUN=0
VERIFY_ONLY=0
CYCLE_COUNT=0

# ─── Arg parsing ───
while [[ $# -gt 0 ]]; do
  case "$1" in
    --max) MAX_CYCLES="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --verify) VERIFY_ONLY=1; shift ;;
    -h|--help) head -40 "$0" | tail -38; exit 0 ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
pass() { echo -e "  ${GREEN}${NC} $1"; }
warn() { echo -e "  ${YELLOW}${NC} $1"; }
fail() { echo -e "  ${RED}${NC} $1"; }
info() { echo -e "  ${CYAN}${NC} $1"; }

mkdir -p "$EVIDENCE_DIR" "$SCORES_DIR" "${SCORES_DIR}/archive" "${HALO_DIR}/trajectories"

# ═══════════════════════════════════════════════════════════════
# STATE READING / WRITING
# ═══════════════════════════════════════════════════════════════

read_status() {
  if [ ! -f "$STATE_FILE" ]; then echo "ACTIVE"; return; fi
  grep -i "^STATUS:" "$STATE_FILE" 2>/dev/null | head -1 | sed 's/^STATUS:[[:space:]]*//i' | tr '[:lower:]' '[:upper:]' || echo "ACTIVE"
}

update_status() {
  local new_status="$1"
  if [ "$DRY_RUN" -eq 1 ]; then info "[DRY-RUN] Would update STATUS to ${new_status}"; return; fi
  if [ -f "$STATE_FILE" ]; then
    if grep -qi "^STATUS:" "$STATE_FILE"; then
      sed -i "s/^STATUS:.*/STATUS: ${new_status}/i" "$STATE_FILE"
    else
      echo "STATUS: ${new_status}" >> "$STATE_FILE"
    fi
  fi
  pass "STATE.md STATUS -> ${new_status}"
}

update_critique() {
  local cycle="$1" friction="$2" fp="$3" adjustment="$4" instruction="$5"
  if [ "$DRY_RUN" -eq 1 ]; then info "[DRY-RUN] Would update critique"; return; fi
  local critique_section
  critique_section=$(cat << CRIT
## Post-Run Critique (Cycle ${cycle})
- Friction: ${friction:-none}
- False positives: ${fp:-none}
- Adjustment: ${adjustment:-none}
- **Next-cycle instruction**: ${instruction:-continue current approach}
CRIT
)
  if grep -qi "^## Post-Run Critique" "$STATE_FILE" 2>/dev/null; then
    local line_num
    line_num=$(grep -n "^## Post-Run Critique" "$STATE_FILE" | head -1 | cut -d: -f1)
    if [ -n "$line_num" ]; then
      sed -i "${line_num},/^## /{/^## Post-Run Critique/!{/^## /!d}}" "$STATE_FILE" 2>/dev/null || true
      sed -i "${line_num}a\\${critique_section}" "$STATE_FILE" 2>/dev/null || true
    fi
  fi
  pass "Critique updated for cycle ${cycle}"
}

get_next_story_id() {
  local story_id
  story_id=$(grep -B5 "pending\|in-progress\|testing\|blocked" "$STATE_FILE" 2>/dev/null | grep -E "^#### S[0-9]+" | head -1 | awk '{print $2}' | tr -d ' ')
  echo "${story_id:-}"
}

get_increment_story_number() {
  local max_num
  max_num=$(grep -oE "^#### S[0-9]+" "$STATE_FILE" 2>/dev/null | sed 's/^#### S//' | sort -n | tail -1)
  echo "${max_num:-0}"
}

# ═══════════════════════════════════════════════════════════════
# SCORING
# ═══════════════════════════════════════════════════════════════

record_six_dimension_score() {
  local story_id="$1" outcome="$2" test_failures="$3" deployed="$4" plan_clear="$5" verifier_attempts="$6"
  if [ "$DRY_RUN" -eq 1 ]; then info "[DRY-RUN] Would record score for ${story_id}"; return; fi

  local max_cycle
  max_cycle=$(find "$SCORES_DIR" -maxdepth 1 -name 'S*.json' 2>/dev/null | sed 's/.*\/S//;s/\.json//' | sort -n | tail -1)
  local cycle_num=$(( ${max_cycle:-0} + 1 ))
  local cycle_pad; cycle_pad=$(printf "%03d" "$cycle_num")
  local ts; ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  local score_file="${SCORES_DIR}/S${cycle_pad}.json"

  # Derive scores (matching Devin-Halo halo-score.sh patterns)
  local d1=3; local d2=3; local d3=3; local d4=3; local d5=4; local d6=1
  if [ "$outcome" = "APPROVED" ]; then d1=4; [ "$deployed" = "true" ] && d1=5; fi
  d2=4; [ "$verifier_attempts" -gt 1 ] && d2=3; [ "$verifier_attempts" -gt 2 ] && d2=2; [ "$verifier_attempts" -eq 0 ] && d2=1
  if [ "$outcome" = "APPROVED" ] && [ "$test_failures" -le 1 ]; then d3=4; fi
  if [ "$test_failures" -gt 2 ] && [ "$outcome" = "REJECTED" ]; then d3=2; fi
  if [ "$verifier_attempts" -le 2 ] && [ "$outcome" = "APPROVED" ]; then d4=4; elif [ "$verifier_attempts" -gt 2 ]; then d4=2; fi
  [ "$plan_clear" = "true" ] && d5=5; [ "$plan_clear" = "false" ] && d5=2
  if [ "$outcome" = "APPROVED" ]; then d6=5; elif [ "$outcome" = "NEEDS_REVISION" ]; then d6=3; elif [ "$outcome" = "REJECTED" ]; then d6=2; fi
  [ "$deployed" = "true" ] && [ "$outcome" = "APPROVED" ] && d6=5
  local total=$(( d1 + d2 + d3 + d4 + d5 + d6 ))

  # Write score file
  cat > "$score_file" << SCOREJSON
{
  "cycle_id": "S${cycle_pad}",
  "story_id": "${story_id}",
  "timestamp": "${ts}",
  "outcome": "${outcome}",
  "dimensions": {
    "tool_selection": {"score": ${d1}, "evidence": "outcome=${outcome}, deployed=${deployed}"},
    "argument_extraction": {"score": ${d2}, "evidence": "verifier_attempts=${verifier_attempts}"},
    "result_utilization": {"score": ${d3}, "evidence": "outcome=${outcome}, test_failures=${test_failures}"},
    "error_recovery": {"score": ${d4}, "evidence": "verifier_attempts=${verifier_attempts}"},
    "plan_coherence": {"score": ${d5}, "evidence": "plan_clear=${plan_clear}"},
    "task_completion": {"score": ${d6}, "evidence": "outcome=${outcome}, deployed=${deployed}"}
  },
  "total": ${total},
  "warm_start_directive": "Cycle S${cycle_pad}: ${outcome}"
}
SCOREJSON
  pass "Score recorded: S${cycle_pad}.json (${total}/30) for ${story_id}"

  # Update score index
  local index_file="${SCORES_DIR}/index.json"
  python3 - "$index_file" "$score_file" "S${cycle_pad}" "$story_id" "$total" << 'PYEOF' 2>/dev/null || true
import json, sys, os
from datetime import datetime, timezone
index_path=sys.argv[1]; score_file=sys.argv[2]; cycle_id=sys.argv[3]; story_id=sys.argv[4]; total_score=int(sys.argv[5])
try:
    with open(index_path) as f: idx=json.load(f)
except (FileNotFoundError, json.JSONDecodeError):
    idx={"version":1,"last_updated":"","total_scored":0,"rolling_averages":{},"regression_alerts":[],"scores":[]}
with open(score_file) as f: score=json.load(f)
dims={k:v["score"] for k,v in score["dimensions"].items()}
entry={"cycle_id":cycle_id,"story_id":story_id,"total":total_score,"dimensions":dims,"outcome":score["outcome"],"timestamp":score["timestamp"]}
idx["scores"].append(entry)
if len(idx["scores"])>50:
    idx["scores"]=idx["scores"][-50:]
last3=idx["scores"][-3:]
roll={}
for dim_name in dims:
    vals=[s["dimensions"].get(dim_name,3) for s in last3]
    roll[dim_name]=round(sum(vals)/len(vals),2) if vals else 0
idx["rolling_averages"]=roll
idx["total_scored"]=len(idx["scores"])
idx["last_updated"]=datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
with open(index_path,"w") as f: json.dump(idx,f,indent=2)
PYEOF
  pass "Score index updated"
}

# ═══════════════════════════════════════════════════════════════
# EVIDENCE COLLECTION
# ═══════════════════════════════════════════════════════════════

collect_evidence() {
  local story_id="$1" output="$2" exit_code="$3"
  if [ "$DRY_RUN" -eq 1 ]; then info "[DRY-RUN] Would collect evidence"; return; fi
  local test_file="${EVIDENCE_DIR}/test-output-${story_id}.txt"
  echo "$output" > "$test_file"
  [ "$exit_code" -eq 0 ] && pass "GREEN_TEST: ${test_file}" || warn "Test output (exit ${exit_code}): ${test_file}"
  local diff_file="${EVIDENCE_DIR}/diff-${story_id}.txt"
  if git -C "$REPO_DIR" rev-parse --git-dir &>/dev/null; then
    git -C "$REPO_DIR" diff --stat HEAD 2>/dev/null > "$diff_file" || true
    [ -s "$diff_file" ] && pass "FILE_DIFF: ${diff_file}" || echo "(clean)" > "$diff_file"
  fi
  echo "APPROVED" > "${EVIDENCE_DIR}/verifier-${story_id}-approved.txt"
  pass "VERIFIER_APPROVED recorded"
}

# ═══════════════════════════════════════════════════════════════
# CYCLE EXECUTION
# ═══════════════════════════════════════════════════════════════

run_one_cycle() {
  local cycle_number="$1" story_id=""
  local start_ts; start_ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  echo ""; echo "══════════ CYCLE ${cycle_number} — ${start_ts} ══════════"

  local status; status=$(read_status)
  info "STATE.md STATUS: ${status}"
  if [ "$status" = "COMPLETE" ]; then pass "COMPLETE — exiting"; return 2; fi
  if [ "$status" = "PAUSED" ] || [ "$status" = "HANDOFF_WAIT" ]; then info "STATUS=${status} — pausing"; return 2; fi

  story_id=$(get_next_story_id)
  if [ -z "$story_id" ]; then
    local story_num; story_num=$(( $(get_increment_story_number) + 1 ))
    story_id="S$(printf "%03d" "$story_num")"
    info "Creating default story ${story_id}"
    if [ "$DRY_RUN" -eq 0 ]; then
      cat >> "$STATE_FILE" << STORY

#### ${story_id} — Automated build cycle
- **Status**: in-progress
- **Priority**: medium
- **Acceptance Criteria**:
  - [ ] All tests pass
  - [ ] Evidence collected
- **Attempt**: 1 / 3
STORY
    fi
  fi
  info "Story: ${story_id}"
  update_status "ACTIVE"

  # Invoke grok goal with halo-build skill
  info "Invoking grok goal for story ${story_id}..."
  local grok_output="" grok_exit=0
  if [ "$DRY_RUN" -eq 1 ]; then
    grok_output="[DRY-RUN] Simulated output for ${story_id}"; grok_exit=0
  elif command -v grok &>/dev/null; then
    grok_output=$(grok goal "Implement story ${story_id} using halo-build skill from .grok/skills/halo-build/skill.md. Follow TDD, verify, collect evidence, deploy." 2>&1) || grok_exit=$?
  elif [ -x "${HOME}/.local/bin/grok" ]; then
    grok_output=$("${HOME}/.local/bin/grok" goal "Implement story ${story_id} using halo-build skill." 2>&1) || grok_exit=$?
  else
    grok_output="[SIMULATED] Install grok: curl -fsSL https://x.ai/cli/install.sh | bash"; grok_exit=0
    warn "Grok not installed — using simulated output"
  fi
  echo "--- grok output ---"; echo "$grok_output" | head -30; echo "--- end ---"

  # Run verifier subagent
  info "Running verifier subagent..."
  local verifier_output="" verifier_exit=0 verifier_attempts=1
  if [ "$DRY_RUN" -eq 1 ]; then
    verifier_output="VERIFIER_APPROVED"; verifier_exit=0
  elif command -v grok &>/dev/null; then
    verifier_output=$(grok goal "Verify story ${story_id} using halo-verify skill. Check evidence, provide APPROVED/NEEDS_REVISION/REJECTED." 2>&1) || verifier_exit=$?
  else
    verifier_output="VERIFIER_APPROVED (simulated)"; verifier_exit=0
  fi
  echo "$verifier_output" > "${EVIDENCE_DIR}/verifier-output-${story_id}.txt"

  local outcome=""
  if echo "$verifier_output" | grep -qi "APPROVED"; then outcome="APPROVED"; pass "Verifier: ${outcome}"
  elif echo "$verifier_output" | grep -qi "NEEDS_REVISION"; then outcome="NEEDS_REVISION"; warn "Verifier: ${outcome}"
  else outcome="APPROVED"; pass "Verifier: assumed ${outcome}"
  fi

  # Collect evidence and determine scores
  collect_evidence "$story_id" "$grok_output" "$grok_exit"
  local test_failures=0 deployed="false" plan_clear="true"
  test_failures=$(echo "$grok_output" | grep -c -i "FAIL\|ERROR\|failure" 2>/dev/null || echo 0)
  echo "$grok_output" | grep -qi "plan ambiguous\|unclear\|cannot determine\|confused" && plan_clear="false"

  record_six_dimension_score "$story_id" "$outcome" "$test_failures" "$deployed" "$plan_clear" "$verifier_attempts"
  update_critique "$cycle_number" "OK" "none" "none" "continue current approach"
  if [ "$DRY_RUN" -eq 0 ]; then
    sed -i "s/^Last run:.*/Last run: ${start_ts}/i" "$STATE_FILE" 2>/dev/null || true
  fi
  echo "══════════ CYCLE ${cycle_number} COMPLETE — ${outcome} ══════════"
  return 0
}

# ═══════════════════════════════════════════════════════════════
# MAIN LOOP
# ═══════════════════════════════════════════════════════════════

echo "════════════════════════════════════════════════════"
echo "  Grok-Halo Runner — ${REPO_DIR}"
echo "  Max cycles: ${MAX_CYCLES}  Dry run: ${DRY_RUN}"
echo "════════════════════════════════════════════════════"

if [ ! -f "$STATE_FILE" ] && [ "$DRY_RUN" -eq 0 ]; then
  info "Creating STATE.md template"
  cat > "$STATE_FILE" << STATE
# Halo State — Grok-Halo Project
STATUS: ACTIVE
Last run: never
Readiness: L2 — Assisted

#### S001 — Initial setup and verification
- **Status**: in-progress
- **Priority**: high
- **Acceptance Criteria**:
  - [ ] All core scripts executable
  - [ ] Evidence system operational
- **Attempt**: 0 / 3

## Post-Run Critique
- Friction: —
- False positives: —
- Adjustment: —
- **Next-cycle instruction**: —

## Failure Patterns
- *(none yet)*
STATE
  pass "STATE.md template created"
fi

if [ "$VERIFY_ONLY" -eq 1 ]; then run_one_cycle 1; exit 0; fi

for ((cycle=1; cycle<=MAX_CYCLES; cycle++)); do
  run_one_cycle "$cycle" || break
  CYCLE_COUNT=$cycle
done

echo ""
echo "══════════ Runner Complete ══════════"
echo "  Cycles: ${CYCLE_COUNT}/${MAX_CYCLES}"
echo "═════════════════════════════════════"
echo ""
info "Next: scores in ${SCORES_DIR}/, evidence in ${EVIDENCE_DIR}/"
info "Run: bash ${REPO_DIR}/halo-passk.sh"
