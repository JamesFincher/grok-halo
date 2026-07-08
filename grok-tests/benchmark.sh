# Grok-Halo Benchmark Suite
# Port of Devin-Halo's benchmark.sh to work with Grok-Halo repo.
# Same 10 dimensions, 100-point scale.
# Scores both: presence of Grok-native files AND quality of workflows.

set -uo pipefail

REPO_DIR="${1:-/root/grok-halo}"
SCORE=0
MAX=100
RESULTS_DIR="/root/grok-halo/.halo/scores"
mkdir -p "$RESULTS_DIR"
TS=$(date -u +%Y%m%dT%H%M%SZ)
RESULT_FILE="${RESULTS_DIR}/bench-${TS}.json"

pass() { echo "  ✅ [${1}pts] $2"; }
fail() { echo "  ❌ [0pts] $2"; }
warn() { echo "  ⚠️  [${1}pts] $3 — $2"; }

# D1: Grok Native Compatibility (15pts)
score_d1() {
  local pts=0
  # AGENTS.md present
  if [ -f "${REPO_DIR}/AGENTS.md" ]; then
    local l; l=$(wc -l < "${REPO_DIR}/AGENTS.md")
    [ "$l" -ge 50 ] && pts=$((pts + 5)) && pass "5" "AGENTS.md present (${l} lines)" || warn "3" "AGENTS.md thin (${l} lines)"
  else
    fail "AGENTS.md missing — Grok won't load project context"
  fi
  # .grok/skills/ with skill.md files
  local sc; sc=$(find "${REPO_DIR}/.grok/skills" -name "skill.md" 2>/dev/null | wc -l)
  [ "$sc" -ge 3 ] && pts=$((pts + 5)) && pass "5" "${sc} Grok-native skills in .grok/skills/"
  [ "$sc" -lt 3 ] && [ "$sc" -ge 1 ] && pts=$((pts + 3)) && warn "3" "Only ${sc} skills" "Need at least 3"
  [ "$sc" -eq 0 ] && fail "No Grok-native skills"
  # No redundant Devin files
  if [ -d "${REPO_DIR}/.devin" ]; then
    warn "2" ".devin directory present (Devin-format, not Grok-native)" "Should use .grok/ only"
  else
    pts=$((pts + 5)); pass "5" "Clean repo — no .devin/ ambiguity"
  fi
  echo "$pts"
}

# D2: Workflow Quality & Depth (15pts)
score_d2() {
  local pts=0
  local init="${REPO_DIR}/.grok/skills/halo-init/skill.md"
  local build="${REPO_DIR}/.grok/skills/halo-build/skill.md"
  local verify="${REPO_DIR}/.grok/skills/halo-verify/skill.md"

  # Build skill has clear /goal checklist structure
  if [ -f "$build" ]; then
    local h2; h2=$(grep -c '^##' "$build" 2>/dev/null || echo 0)
    local chk; chk=$(grep -c '\- \[ \]' "$build" 2>/dev/null || echo 0)
    if [ "$h2" -ge 3 ] && [ "$chk" -ge 5 ]; then
      pts=$((pts + 5)); pass "5" "Build skill has ${h2} sections, ${chk} checklist items"
    else
      warn "3" "Build skill weak (${h2} sections, ${chk} checklist)" "Needs more structure"
    fi
  else
    fail "halo-build skill missing"
  fi

  # Verifier has maker/checker split via subagent
  if [ -f "$verify" ]; then
    if grep -qi "subagent\|spawn\|parallel\|separate.session\|cannot.mark" "$verify"; then
      pts=$((pts + 5)); pass "5" "Verifier uses Grok subagent isolation"
    else
      warn "2" "No subagent reference in verifier" "Missing Grok parallelism"
    fi
  fi

  # Economic governance present
  local budget="${REPO_DIR}/halo-budget.md"
  local config="${REPO_DIR}/HALO.md"
  if [ -f "$budget" ] && grep -qi "spend\|cost.*breaker\|budget\|threshold" "$budget"; then
    pts=$((pts + 5)); pass "5" "Economic governance (spend ledger / circuit breaker)"
  else
    fail "No economic governance — unbounded cost risk"
  fi

  echo "$pts"
}

# D3: Evidence & Verification (10pts)
score_d3() {
  local pts=0
  local verify="${REPO_DIR}/.grok/skills/halo-verify/skill.md"
  if [ -f "$verify" ]; then
    if grep -qi "GREEN_TEST\|DEPLOY_OK\|FILE_DIFF\|typed.evidence\|evidence.gate\|certificate" "$verify"; then
      pts=$((pts + 5)); pass "5" "Typed evidence certificates required"
    else
      fail "No typed evidence in verifier"
    fi
    if grep -qi "testability\|untestable\|weasel\|observable.*binary" "$verify"; then
      pts=$((pts + 5)); pass "5" "Acceptance criteria testability pre-check"
    else
      warn "2" "No testability validation" "Untestable criteria slip through"
    fi
  fi
  echo "$pts"
}

# D4: Loop Resilience (10pts)
score_d4() {
  local pts=0
  local build="${REPO_DIR}/.grok/skills/halo-build/skill.md"
  if [ -f "$build" ]; then
    grep -qi "no.progress\|oscillation\|identical.state\|halt.*same\|file.delta" "$build" && \
      pts=$((pts + 5)) && pass "5" "No-progress detection (oscillation guard)" || \
      fail "No no-progress detection"
    grep -qi "failure.pattern\|known.failure\|proactive\|pre.check" "$build" && \
      pts=$((pts + 5)) && pass "5" "Failure pattern accumulation" || \
      warn "2" "No failure pattern tracking"
  fi
  echo "$pts"
}

# D5: Context Intelligence (10pts)
score_d5() {
  local pts=0
  local build="${REPO_DIR}/.grok/skills/halo-build/skill.md"
  if [ -f "$build" ]; then
    grep -qi "context.clear\|phase.sep\|flush\|plan.*execute.*verify\|clear.context" "$build" && \
      pts=$((pts + 5)) && pass "5" "Context window management" || \
      warn "2" "No context management"
    grep -qi "warm.start\|critique.*last\|attempt.history\|last.3\|carry.over\|warm_start" "$build" && \
      pts=$((pts + 5)) && pass "5" "Warm-start from critique history" || \
      warn "2" "No warm-start"
  fi
  echo "$pts"
}

# D6: Security & Safety (10pts)
score_d6() {
  local pts=0
  local agents="${REPO_DIR}/AGENTS.md"
  local init="${REPO_DIR}/.grok/skills/halo-init/skill.md"
  if [ -f "$init" ] && grep -qi "secret.scan\|credential\|hardcoded\|api.key.*leak" "$init"; then
    pts=$((pts + 5)); pass "5" "Secret detection in init"
  else
    warn "2" "No secret scanning"
  fi
  if [ -f "$agents" ]; then
    grep -qi "deny\|never.allow\|hard.block\|forbidden\|rm.*rf\|blocked\|DENIED" "$agents" && \
      pts=$((pts + 5)) && pass "5" "Denied operations list" || \
      fail "No denied operations list"
  fi
  echo "$pts"
}

# D7: Multi-Agent / Grok Parallelism (5pts)
score_d7() {
  local pts=0
  local verify="${REPO_DIR}/.grok/skills/halo-verify/skill.md"
  if [ -f "$verify" ]; then
    grep -qi "subagent\|spawn\|parallel\|skeptic.*logician\|debate.*consensus\|multi.agent" "$verify" && \
      pts=5 && pass "5" "Multi-agent/subagent verification" || \
      warn "2" "No Grok parallel subagent usage"
  fi
  echo "$pts"
}

# D8: Structural Integrity (10pts)
score_d8() {
  local pts=0
  local missing=0
  for f in .grok/skills/halo-init/skill.md .grok/skills/halo-build/skill.md .grok/skills/halo-verify/skill.md AGENTS.md HALO.md STATE.md; do
    [ -f "${REPO_DIR}/${f}" ] || missing=$((missing + 1))
  done
  [ "$missing" -eq 0 ] && pts=$((pts + 5)) && pass "5" "All 6 core files present" || fail "${missing} required files missing"

  local bad=0
  for s in "${REPO_DIR}"/.grok/skills/*/skill.md; do
    [ -f "$s" ] || continue
    local first; first=$(head -1 "$s" 2>/dev/null)
    [ "$first" = "---" ] || bad=$((bad + 1))
  done
  [ "$bad" -eq 0 ] && pts=$((pts + 5)) && pass "5" "All skills have YAML frontmatter" || fail "${bad} skills missing frontmatter"
  echo "$pts"
}

# D9: Documentation (5pts)
score_d9() {
  local pts=0
  local readme="${REPO_DIR}/README.md"
  [ -f "$readme" ] || { fail "README missing"; echo 0; return; }
  local l; l=$(wc -l < "$readme")
  [ "$l" -ge 200 ] && pts=5 && pass "5" "README comprehensive (${l} lines)" || \
    warn "3" "README ${l} lines" "Should be 200+"
  echo "$pts"
}

# D10: Testability & Self-Test (10pts)
score_d10() {
  local pts=0
  local runner="${REPO_DIR}/grok-halo-runner.sh"
  if [ -x "$runner" ]; then
    pts=$((pts + 5)); pass "5" "grok-halo-runner.sh executable"
  else
    [ -f "$runner" ] && warn "3" "runner exists but not executable" "chmod +x" || fail "runner missing"
  fi
  if [ -f "${REPO_DIR}/setup-grok-halo.sh" ]; then
    pts=$((pts + 5)); pass "5" "setup-grok-halo.sh installer present"
  else
    fail "No setup script — can't bootstrap"
  fi
  echo "$pts"
}

# ─── MAIN ───
echo "════════════════════════════════════════════════════"
echo "GROK-HALO BENCHMARK SUITE"
echo "Target: ${REPO_DIR}"
echo "Timestamp: ${TS}"
echo "════════════════════════════════════════════════════"
echo ""

D1=$(score_d1); echo "D1  Grok Native:          ${D1}/15"
D2=$(score_d2); echo "D2  Workflow Quality:      ${D2}/15"
D3=$(score_d3); echo "D3  Evidence & Verify:     ${D3}/10"
D4=$(score_d4); echo "D4  Loop Resilience:       ${D4}/10"
D5=$(score_d5); echo "D5  Context Intelligence:  ${D5}/10"
D6=$(score_d6); echo "D6  Security & Safety:     ${D6}/10"
D7=$(score_d7); echo "D7  Grok Parallelism:      ${D7}/5"
D8=$(score_d8); echo "D8  Structural Integrity:  ${D8}/10"
D9=$(score_d9); echo "D9  Documentation:         ${D9}/5"
D10=$(score_d10); echo "D10 Testability:          ${D10}/10"

TOTAL=$((D1 + D2 + D3 + D4 + D5 + D6 + D7 + D8 + D9 + D10))
echo ""
echo "════════════════════════════════════════════════════"
echo "TOTAL SCORE: ${TOTAL}/100"
echo "════════════════════════════════════════════════════"

cat > "$RESULT_FILE" << JSON
{
  "timestamp": "${TS}",
  "repo": "${REPO_DIR}",
  "commit": "$(cd "$REPO_DIR" && git rev-parse --short HEAD 2>/dev/null || echo 'unknown')",
  "total_score": ${TOTAL},
  "max_score": 100,
  "dimensions": {
    "native_compat": ${D1},
    "workflow_quality": ${D2},
    "evidence": ${D3},
    "resilience": ${D4},
    "context": ${D5},
    "security": ${D6},
    "grok_parallel": ${D7},
    "structure": ${D8},
    "docs": ${D9},
    "testability": ${D10}
  }
}
JSON
echo "Result saved: ${RESULT_FILE}"
echo "$TOTAL"
