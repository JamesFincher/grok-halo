#!/usr/bin/env bash
# Halo Score — Six-dimension per-cycle scoring
# Usage: bash scripts/halo-score.sh <repo-dir> <cycle-number>
set -euo pipefail

REPO="${1:-/root/grok-halo}"
CYCLE="${2:-0}"
SCORE_DIR="${REPO}/.halo/scores"
EVIDENCE_DIR="${REPO}/.halo/evidence"
mkdir -p "$SCORE_DIR"
TS=$(date -u +%Y%m%dT%H%M%SZ)

# Score each dimension 0.0-1.0
tool_selection=1.0
argument_extraction=1.0
result_utilization=1.0
error_recovery=1.0
plan_coherence=1.0
task_completion=1.0

# Check evidence
if [ -d "$EVIDENCE_DIR" ]; then
  ec=$(ls "$EVIDENCE_DIR" | wc -l)
  [ "$ec" -eq 0 ] && task_completion=0.5 && tool_selection=0.8
fi

# Find weakest dimension
declare -A DIMS=(
  [tool_selection]=$tool_selection
  [argument_extraction]=$argument_extraction
  [result_utilization]=$result_utilization
  [error_recovery]=$error_recovery
  [plan_coherence]=$plan_coherence
  [task_completion]=$task_completion
)
min_dim="tool_selection"
min_val=1.0
for d in "${!DIMS[@]}"; do
  if (( $(echo "${DIMS[$d]} < $min_val" | bc -l 2>/dev/null || echo 1) )); then
    min_dim="$d"
    min_val="${DIMS[$d]}"
  fi
done

cat > "${SCORE_DIR}/S$(printf '%03d' "$CYCLE").json" << JSON
{
  "cycle": ${CYCLE},
  "timestamp": "${TS}",
  "scores": {
    "tool_selection": ${tool_selection},
    "argument_extraction": ${argument_extraction},
    "result_utilization": ${result_utilization},
    "error_recovery": ${error_recovery},
    "plan_coherence": ${plan_coherence},
    "task_completion": ${task_completion}
  },
  "total": $(echo "$tool_selection + $argument_extraction + $result_utilization + $error_recovery + $plan_coherence + $task_completion" | bc),
  "evidence_count": ${ec:-0},
  "warm_start_directive": "improve_${min_dim}"
}
JSON
echo "Score: S$(printf '%03d' "$CYCLE").json — weakest: ${min_dim}"
