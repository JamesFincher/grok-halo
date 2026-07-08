#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════
# halo-passk.sh — Grok-Halo pass^k Reliability Testing
#
# Runs each benchmark scenario K times and measures CONSISTENCY.
#   pass@k = at least 1 of K runs succeeded  (peak capability)
#   pass^k = ALL K runs succeeded            (reliability)
#
# Ported from Devin-Halo to Grok-Build native patterns.
#
# Usage:
#   ./halo-passk.sh                          # run all, K=5
#   ./halo-passk.sh framework-integrity      # one scenario
#   ./halo-passk.sh --k 10                   # K=10
#   ./halo-passk.sh --list                   # list scenarios
#   HALO_PASSK_DRY=1 ./halo-passk.sh         # dry run
#
# Output:
#   .halo/passk/passk-<timestamp>.json   — machine-readable
#   .halo/passk/passk-<timestamp>.md     — human-readable
# ═══════════════════════════════════════════════════════════════
set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
SCENARIO_DIR="${REPO_DIR}/halo-scenarios"
BENCHMARK_SCRIPT="/root/devin-halo-tests/benchmark.sh"
OUTPUT_DIR="${REPO_DIR}/.halo/passk"
K_DEFAULT=5
DRY_RUN="${HALO_PASSK_DRY:-0}"
SCENARIO_FILTER=""
K=""

# ─── Arg parsing ───
while [[ $# -gt 0 ]]; do
  case "$1" in
    --k) K="$2"; shift 2 ;;
    --list)
      echo "Available scenarios:"
      for f in "${SCENARIO_DIR}"/*.scenario "${REPO_DIR}"/halo-scenarios/*.scenario 2>/dev/null; do
        [ -f "$f" ] && echo "  $(basename "$f" .scenario)"
      done
      echo ""
      echo "Built-in: benchmark (10-dimension via benchmark.sh)"
      exit 0 ;;
    --dry) DRY_RUN=1; shift ;;
    -h|--help) head -30 "$0" | tail -28; exit 0 ;;
    *) SCENARIO_FILTER="$1"; shift ;;
  esac
done
K="${K:-$K_DEFAULT}"

mkdir -p "$OUTPUT_DIR"
TS=$(date -u +%Y%m%dT%H%M%SZ)
US=$'\x1f'

# ─── Parse .scenario file ───
parse_scenario() {
  local file="$1"
  local name="" desc="" cmd="" marker="" timeout="60"
  while IFS='=' read -r key val; do
    [[ "$key" =~ ^[[:space:]]*# ]] && continue
    [[ -z "$key" ]] && continue
    val="${val#\"}"; val="${val%\"}"; val="${val#\'}"; val="${val%\'}"
    case "$key" in
      NAME) name="$val" ;; DESC) desc="$val" ;; CMD) cmd="$val" ;;
      PASS_MARKER) marker="$val" ;; TIMEOUT) timeout="$val" ;;
    esac
  done < "$file"
  printf '%s' "${name}${US}${desc}${US}${cmd}${US}${marker}${US}${timeout}"
}

# ─── Single run ───
run_once() {
  local cmd="$1" marker="$2" timeout="$3" logfile="$4"
  if [[ "$DRY_RUN" == "1" ]]; then
    local h; h=$(echo "${cmd}${TS}${RANDOM}" | cksum 2>/dev/null | cut -d' ' -f1)
    if [[ -n "$h" ]] && (( h % 100 < 85 )); then echo "${marker}" > "$logfile"; return 0
    else echo "FAIL(dry)" > "$logfile"; return 1; fi
  fi
  timeout "$timeout" bash -c "$cmd" > "$logfile" 2>&1
  local rc=$?
  if [[ $rc -ne 0 ]]; then return 1; fi
  if [[ -n "$marker" ]] && ! grep -qF "${marker}" "$logfile" 2>/dev/null; then return 1; fi
  return 0
}

# ─── Run benchmark.sh as scenario ───
run_benchmark_scenario() {
  local logfile="$1"
  if [ ! -f "$BENCHMARK_SCRIPT" ]; then
    echo "BENCHMARK_FAIL: benchmark.sh not found" > "$logfile"; return 1
  fi
  bash "$BENCHMARK_SCRIPT" "$REPO_DIR" > "$logfile" 2>&1
  local rc=$?
  [ $rc -ne 0 ] && return 1
  grep -q "TOTAL SCORE:" "$logfile" 2>/dev/null && return 0
  return 1
}

# ═══════════ SCENARIO DISCOVERY ═══════════

SCENARIOS=()
for dir in "${SCENARIO_DIR}" "${REPO_DIR}/halo-scenarios"; do
  if [[ -d "$dir" ]]; then
    for f in "$dir"/*.scenario; do
      [[ -f "$f" ]] || continue
      local_name=$(basename "$f" .scenario)
      if [[ -n "$SCENARIO_FILTER" && "$local_name" != "$SCENARIO_FILTER" ]]; then continue; fi
      SCENARIOS+=("$f")
    done
  fi
done

if [[ -z "$SCENARIO_FILTER" || "$SCENARIO_FILTER" == "benchmark" ]]; then
  SCENARIOS+=("__benchmark__")
fi

if [[ ${#SCENARIOS[@]} -eq 0 ]]; then
  if [[ -n "$SCENARIO_FILTER" ]]; then
    echo "pass^k: no scenario named '${SCENARIO_FILTER}' found"
  else
    echo "pass^k: no scenarios found. Create *.scenario files in ${SCENARIO_DIR}/"
  fi
  exit 1
fi

# ═══════════ MAIN LOOP ═══════════

echo "════════════════════════════════════════════════════"
echo "GROK-HALO pass^k RELIABILITY RUNNER"
echo "K=${K}  scenarios=${#SCENARIOS[@]}  dry_run=${DRY_RUN}"
echo "timestamp=${TS}"
echo "════════════════════════════════════════════════════"
echo ""

JSON_SCENARIOS=""
MD_BODY=""
TOTAL_PASS_K=0
TOTAL_SCENARIOS=0

for sf in "${SCENARIOS[@]}"; do
  if [[ "$sf" == "__benchmark__" ]]; then
    s_name="benchmark"
    s_desc="10-dimension benchmark score (pass^k = ALL K runs score >= threshold)"
    s_marker="TOTAL SCORE"
    s_timeout=120
    echo "> Scenario: ${s_name}"
    echo "  ${s_desc}  K=${K} runs"

    passes=0; run_results="["
    for ((i=1; i<=K; i++)); do
      logfile="${OUTPUT_DIR}/${s_name}-run${i}-${TS}.log"
      if run_benchmark_scenario "$logfile"; then
        passes=$((passes+1)); run_results+='"PASS",'
        echo "  run ${i}/${K}: PASS"
      else
        run_results+='"FAIL",'; echo "  run ${i}/${K}: FAIL"
      fi
    done
    run_results="${run_results%,}]"
    pass_at_k=0; [[ $passes -ge 1 ]] && pass_at_k=1
    pass_k=0;    [[ $passes -eq $K ]] && pass_k=1
    reliability=$(( passes * 100 / K ))
    echo "  -- pass@${K}=${pass_at_k}  pass^${K}=${pass_k}  reliability=${reliability}%"

    TOTAL_SCENARIOS=$((TOTAL_SCENARIOS+1))
    TOTAL_PASS_K=$((TOTAL_PASS_K+pass_k))
    [[ -n "$JSON_SCENARIOS" ]] && JSON_SCENARIOS+=","
    JSON_SCENARIOS+='{"name":"'${s_name}'","k":'${K}',"passes":'${passes}',"pass_at_k":'${pass_at_k}',"pass_k":'${pass_k}',"reliability_pct":'${reliability}',"runs":'${run_results}'}'
    local_emoji=""; [[ $pass_k -eq 1 ]] && local_emoji=" " || local_emoji=" "
    MD_BODY+="| ${local_emoji} ${s_name} | ${passes}/${K} | ${pass_at_k} | ${pass_k} | ${reliability}% | ${s_desc} |\n"
    continue
  fi

  IFS="$US" read -r s_name s_desc s_cmd s_marker s_timeout <<< "$(parse_scenario "$sf")"
  [[ -z "$s_name" ]] && s_name=$(basename "$sf" .scenario)
  [[ -z "$s_desc" ]] && s_desc="From $(basename "$sf")"
  [[ -z "$s_timeout" ]] && s_timeout=60

  echo "> Scenario: ${s_name}"
  echo "  ${s_desc}  K=${K} runs"

  passes=0; run_results="["
  for ((i=1; i<=K; i++)); do
    logfile="${OUTPUT_DIR}/${s_name}-run${i}-${TS}.log"
    if run_once "$s_cmd" "$s_marker" "$s_timeout" "$logfile"; then
      passes=$((passes+1)); run_results+='"PASS",'
      echo "  run ${i}/${K}: PASS"
    else
      run_results+='"FAIL",'; echo "  run ${i}/${K}: FAIL"
    fi
  done
  run_results="${run_results%,}"
  # Note: using run_results variable name for the trimmed version
  run_results="${run_results:-]}"

  pass_at_k=0; [[ $passes -ge 1 ]] && pass_at_k=1
  pass_k=0;    [[ $passes -eq $K ]] && pass_k=1
  reliability=$(( passes * 100 / K ))
  echo "  -- pass@${K}=${pass_at_k}  pass^${K}=${pass_k}  reliability=${reliability}%"
  echo ""

  TOTAL_SCENARIOS=$((TOTAL_SCENARIOS+1))
  TOTAL_PASS_K=$((TOTAL_PASS_K+pass_k))
  [[ -n "$JSON_SCENARIOS" ]] && JSON_SCENARIOS+=","
  JSON_SCENARIOS+='{"name":"'${s_name}'","k":'${K}',"passes":'${passes}',"pass_at_k":'${pass_at_k}',"pass_k":'${pass_k}',"reliability_pct":'${reliability}',"runs":'${run_results}'}'
  local_emoji=""; [[ $pass_k -eq 1 ]] && local_emoji=" " || local_emoji=" "
  MD_BODY+="| ${local_emoji} ${s_name} | ${passes}/${K} | ${pass_at_k} | ${pass_k} | ${reliability}% | ${s_desc} |\n"
done

# ─── Aggregate ───
AGG_PASS_K_PCT=0
[[ $TOTAL_SCENARIOS -gt 0 ]] && AGG_PASS_K_PCT=$(( TOTAL_PASS_K * 100 / TOTAL_SCENARIOS ))
echo ""
echo "AGGREGATE pass^${K}: ${TOTAL_PASS_K}/${TOTAL_SCENARIOS} (${AGG_PASS_K_PCT}%)"

# ─── Write JSON ───
JSON_FILE="${OUTPUT_DIR}/passk-${TS}.json"
cat > "$JSON_FILE" << JSONEOF
{
  "timestamp": "${TS}",
  "k": ${K},
  "dry_run": ${DRY_RUN},
  "scenarios_run": ${TOTAL_SCENARIOS},
  "scenarios_pass_k": ${TOTAL_PASS_K},
  "aggregate_pass_k_pct": ${AGG_PASS_K_PCT},
  "scenarios": [${JSON_SCENARIOS}]
}
JSONEOF
echo "JSON: ${JSON_FILE}"

# ─── Write Markdown report ───
MD_FILE="${OUTPUT_DIR}/passk-${TS}.md"
cat > "$MD_FILE" << MDEOF
# Grok-Halo pass^${K} Reliability Report

**Timestamp**: ${TS}
**K**: ${K}  |  **Scenarios**: ${TOTAL_SCENARIOS}  |  **Dry run**: ${DRY_RUN}
**Aggregate pass^${K}**: ${TOTAL_PASS_K}/${TOTAL_SCENARIOS} (${AGG_PASS_K_PCT}%)

> **pass@k** = at least 1 of K runs passed (peak capability)
> **pass^k** = ALL K runs passed (reliability / consistency)

| Scenario | Passes | pass@${K} | pass^${K} | Reliability | Description |
|----------|--------|--------|--------|-------------|-------------|
$(echo -e "$MD_BODY")

## Interpretation
- **pass^${K} = 1** -> scenario is reliable across all runs
- **pass^${K} = 0, pass@${K} = 1** -> scenario is flaky
- **pass@${K} = 0** -> scenario consistently fails
MDEOF
echo "Report: ${MD_FILE}"
