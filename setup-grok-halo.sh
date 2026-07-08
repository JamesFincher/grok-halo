#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════
# setup-grok-halo.sh — Grok-Halo Installer
# Installs Grok Build CLI, creates directory structure, copies
# skill files, and verifies the installation.
#
# Grok Build native patterns:
#   - Skills loaded from .grok/skills/<name>/skill.md
#   - AGENTS.md at root read by Grok natively
#   - Headless mode: grok -p "prompt"
#   - /goal mode: grok goal "autonomous task with verification checklist"
#   - Parallel subagents: grok spawn <n>
#
# Usage:
#   bash setup-grok-halo.sh               # full install
#   bash setup-grok-halo.sh --verify-only  # verify only
#   bash setup-grok-halo.sh --dry-run     # dry run
# ═══════════════════════════════════════════════════════════════
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
GROK_BIN="${HOME}/.local/bin/grok"
MODE="${1:-full}"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'
pass() { echo -e "  ${GREEN}${NC} $1"; }
warn() { echo -e "  ${YELLOW}${NC} $1"; }
fail() { echo -e "  ${RED}${NC} $1"; exit 1; }
info() { echo -e "  ${CYAN}${NC} $1"; }

DRY=""
if [ "$MODE" = "--dry-run" ]; then
  DRY="echo [DRY-RUN]"
  MODE="full"
  echo -e "${YELLOW}═══ DRY RUN MODE ═══${NC}"
fi

# ─── Install Grok Build CLI ───
install_grok() {
  echo ""
  echo "═══ Installing Grok Build CLI ═══"
  if command -v grok &>/dev/null || [ -x "$GROK_BIN" ]; then
    local ver
    ver=$(grok --version 2>/dev/null || echo "installed")
    pass "Grok Build CLI already installed: ${ver}"
    return 0
  fi
  info "Installing Grok Build from https://x.ai/cli/install.sh ..."
  if [ -n "$DRY" ]; then
    $DRY "curl -fsSL https://x.ai/cli/install.sh | bash"
  else
    if curl -fsSL https://x.ai/cli/install.sh | bash; then
      pass "Grok Build CLI installed"
      export PATH="${HOME}/.local/bin:${PATH}"
    else
      fail "Grok Build CLI installation failed"
      return 1
    fi
  fi
  return 0
}

# ─── Create directory structure ───
create_dirs() {
  echo ""
  echo "═══ Creating directory structure ═══"
  local dirs=(
    ".grok/skills/halo-build"
    ".grok/skills/halo-verify"
    ".grok/skills/halo-init"
    ".grok/skills/halo-handoff"
    ".halo/evidence"
    ".halo/scores"
    ".halo/scores/archive"
    ".halo/passk"
    ".halo/dashboard"
    ".halo/trajectories"
    "halo-scenarios"
  )
  for d in "${dirs[@]}"; do
    if [ -n "$DRY" ]; then
      $DRY "mkdir -p ${REPO_DIR}/${d}"
    else
      mkdir -p "${REPO_DIR}/${d}"
      pass "Created ${d}/"
    fi
  done
}

# ─── Generate Grok-native skill files ───
write_skill_halo_build() {
  local dir="${REPO_DIR}/.grok/skills/halo-build"
  local file="${dir}/skill.md"
  if [ -n "$DRY" ]; then $DRY "Write ${file}"; return; fi
  mkdir -p "$dir"
  cat > "$file" << 'SKILL'
---
name: halo-build
description: Grok-Halo Build Loop — autonomous story-by-story development with TDD, economic governance, evidence certificates, and cost circuit breakers. Invoke via: grok goal "autonomous task with halo-build skill"
allowed-tools: [Bash, Edit, Read, Write, Grep, Glob, Execute]
---
# Grok-Halo Build — Autonomous Build Loop
Implements full Halo build cycle for Grok Build native. Designed for autonomous story-by-story development.

## When to Use
- After /halo-init has generated a backlog in STATE.md
- When there are pending stories in STATE.md
- When you want autonomous build + verify + deploy cycles

## Build Cycle Steps
1. Economic pre-check — reads budget from HALO.md, computes running token spend
2. Warm-start — reads last 3 critiques from STATE.md
3. No-progress detection — compares git state to last cycle
4. Pick story — selects next story from backlog
5. Plan phase — designs implementation approach. Context clears after planning
6. Execute phase — writes tests first (TDD), implements code, runs tests
7. Verify phase — invokes /halo-verify as separate subagent
8. Collect evidence — captures typed certificates into .halo/evidence/
9. Build — runs build command, checks for errors
10. Deploy — deploys to preview environment (never production)
11. Post-cycle critique — records what went well, what failed
12. Update state — marks story done in STATE.md, rotates coverage baseline

## Grok Build Integration
- Use `grok goal` for each story with verification checklist
- Use `grok spawn <n>` for parallel subagents during verification
- Use `grok -p "prompt"` for headless tool commands
- Skills auto-loaded from .grok/skills/halo-build/skill.md
SKILL
  pass "Wrote .grok/skills/halo-build/skill.md"
}

write_skill_halo_verify() {
  local dir="${REPO_DIR}/.grok/skills/halo-verify"
  local file="${dir}/skill.md"
  if [ -n "$DRY" ]; then $DRY "Write ${file}"; return; fi
  mkdir -p "$dir"
  cat > "$file" << 'SKILL'
---
name: halo-verify
description: Grok-Halo Verifier — maker/checker split with typed evidence certificates, testability gating, and multi-agent reflection. Invoke after implementation before deploy.
allowed-tools: [Read, Grep, Bash, Glob]
---
# Grok-Halo Verify — Independent Verification
Performs independent verification as a SEPARATE subagent session. Cannot mark its own work done.

## Verification Process
1. Testability gate — checks each criterion: Observable, Binary-verifiable, Test-mapped, Specific
2. Criterion check — verifies each criterion is implemented and tested
3. Typed evidence collection — requires GREEN_TEST, FILE_DIFF, DEPLOY_OK, COVERAGE_DELTA
4. Multi-agent reflection — Skeptic/Logician/Creative debate, max 2 rounds
5. Verdict — APPROVED / NEEDS_REVISION / REJECTED

## Evidence Protocol
Verifier BLOCKS APPROVED if:
- Test output file MISSING or empty
- Deploy URL file MISSING
- Coverage delta >10% regression from baseline
- Denylist paths (dist/, node_modules/, .env) in diff
SKILL
  pass "Wrote .grok/skills/halo-verify/skill.md"
}

write_skill_halo_init() {
  local dir="${REPO_DIR}/.grok/skills/halo-init"
  local file="${dir}/skill.md"
  if [ -n "$DRY" ]; then $DRY "Write ${file}"; return; fi
  mkdir -p "$dir"
  cat > "$file" << 'SKILL'
---
name: halo-init
description: Grok-Halo Init — project initialization and backlog generation. Studies project, generates STATE.md with stories, sets up .grok/skills/, performs readiness checks.
allowed-tools: [Bash, Edit, Read, Write, Grep, Glob, Execute]
---
# Grok-Halo Init — Project Initialization
Initializes a new Grok-Halo project. Studies codebase, generates structured backlog, sets up skill directories.

## What This Skill Does
1. Project study — detects language, framework, test runner, package manager
2. STATE.md generation — creates state file with project profile and backlog
3. AGENTS.md setup — generates Grok-native AGENTS.md with build/test commands
4. HALO.md setup — creates configuration with economic governance and denylist paths
5. Skill directory structure — ensures .grok/skills/ has all Halo skills
6. Readiness check — verifies Git is initialized and skills are valid
SKILL
  pass "Wrote .grok/skills/halo-init/skill.md"
}

write_skill_halo_handoff() {
  local dir="${REPO_DIR}/.grok/skills/halo-handoff"
  local file="${dir}/skill.md"
  if [ -n "$DRY" ]; then $DRY "Write ${file}"; return; fi
  mkdir -p "$dir"
  cat > "$file" << 'SKILL'
---
name: halo-handoff
description: Grok-Halo Handoff — managed story transition to external sessions when max local retries exhausted. Handles context packaging and reintegration.
allowed-tools: [Bash, Read, Write, Grep]
---
# Grok-Halo Handoff — Managed Story Handoff
Handles transition of a story from local build loop to external session when local attempts exhausted.

## When to Use
- Story exhausted max attempts (default 3)
- Story requires external API or desktop testing
- Story blocked on human decision

## Handoff Protocol
1. Branch creation — creates halo/handoff-S<NNN>-<timestamp> branch
2. Context package — writes .halo/handoff/S<NNN>-context.json with story details
3. Handoff record — updates STATE.md with HANDOFF_WAIT status
4. Reintegration — on completion, merges handoff branch, runs verify cycle
5. Escalation — if handoff fails, records as BLOCKED
SKILL
  pass "Wrote .grok/skills/halo-handoff/skill.md"
}

# ─── Write AGENTS.md (Grok-native) ───
write_agents_md() {
  local file="${REPO_DIR}/AGENTS.md"
  if [ -n "$DRY" ]; then $DRY "Write ${file}"; return; fi
  if [ -f "$file" ] && [ "$(wc -l < "$file" 2>/dev/null || echo 0)" -ge 30 ]; then
    pass "AGENTS.md already exists — skipping"
    return
  fi
  cat > "$file" << 'AGENTS'
# AGENTS.md — Grok-Halo
**Voice**: Direct. Evidence-first. No vibes.
**Prime directive**: Deployed code lives. Every cycle earns its keep.

## Build & Test Commands
```bash
# Grok Build headless mode
grok -p "run tests and report results"
# Goal mode
grok goal "run the full test suite and verify all tests pass"
```

## Evidence Protocol — Mandatory
Every build cycle MUST produce typed evidence certificates.

### Required Certificates Per Cycle
| Certificate | Source | Required | Format |
|-------------|--------|----------|--------|
| GREEN_TEST | Full test run | YES | .halo/evidence/test-output-S<NNN>.txt |
| DEPLOY_OK | Preview URL | YES | .halo/evidence/deploy-S<NNN>.txt |
| FILE_DIFF | Git diff | YES | Implicit via commit |
| VERIFIER_APPROVED | Verifier verdict | YES | APPROVED/REJECTED/NEEDS_REVISION |
| SCORE_RECORDED | Six-dimension score | YES | .halo/scores/S<NNN>.json |

## Cycle Discipline
1. TDD first: Tests before code
2. Evidence before commit: Every piece collected before git add
3. One story per commit: Each commit deploys exactly one story
4. No-progress detection: If git state identical AND no story deployed, halt
5. Six-dimension self-scoring: Every cycle produces .halo/scores/S<NNN>.json
AGENTS
  pass "Wrote AGENTS.md"
}

# ─── Write STATE.md template ───
write_state_md() {
  local file="${REPO_DIR}/STATE.md"
  if [ -n "$DRY" ]; then $DRY "Write ${file}"; return; fi
  if [ -f "$file" ] && [ "$(wc -l < "$file" 2>/dev/null || echo 0)" -ge 20 ]; then
    pass "STATE.md already exists — skipping"
    return
  fi
  cat > "$file" << 'STATE'
# Halo State — Grok-Halo Project
STATUS: ACTIVE
Last run: never
Readiness: L2 — Assisted

## Project Profile
- Project name: Grok-Halo
- Language: bash / python
- Test runner: halo-passk.sh
- Build command: bash setup-grok-halo.sh

## Build Backlog
| Status | Count |
|--------|-------|
| Pending | 0 |
| In Progress | 0 |
| Deployed | 0 |
| Total | 0 |

## Current Story
- **Story ID**: —
- **Status**: idle
- **Attempt**: 0 / 3

## Post-Run Critique
- Friction: —
- False positives: —
- Adjustment: —
- **Next-cycle instruction**: —

## Failure Patterns
- *(none yet)*
STATE
  pass "Wrote STATE.md"
}

# ─── Make scripts executable ───
make_executable() {
  echo ""
  echo "═══ Setting executable permissions ═══"
  for script in setup-grok-halo.sh grok-halo-runner.sh halo-passk.sh; do
    if [ -f "${REPO_DIR}/${script}" ]; then
      [ -z "$DRY" ] && chmod +x "${REPO_DIR}/${script}"
      pass "chmod +x ${script}"
    fi
  done
}

# ─── Verify installation ───
verify() {
  echo ""
  echo "═══ Verification ═══"
  local errors=0
  if command -v grok &>/dev/null || [ -x "$GROK_BIN" ]; then
    pass "Grok Build CLI available"
  else
    warn "Grok Build CLI not in PATH"
  fi
  for d in .grok/skills/halo-build .grok/skills/halo-verify .grok/skills/halo-init .grok/skills/halo-handoff; do
    [ -d "${REPO_DIR}/${d}" ] && pass "Directory: ${d}/" || { warn "Missing: ${d}/"; errors=$((errors+1)); }
  done
  for s in halo-build halo-verify halo-init halo-handoff; do
    local sf="${REPO_DIR}/.grok/skills/${s}/skill.md"
    if [ -f "$sf" ]; then
      local first
      first=$(head -1 "$sf" 2>/dev/null)
      if [ "$first" = "---" ] && grep -qi '^name:' "$sf" && grep -qi '^description:' "$sf"; then
        pass "Skill valid: ${s}"
      else
        warn "Skill ${s} missing frontmatter"
        errors=$((errors+1))
      fi
    else
      warn "Missing: ${sf}"
      errors=$((errors+1))
    fi
  done
  for script in setup-grok-halo.sh grok-halo-runner.sh halo-passk.sh; do
    [ -x "${REPO_DIR}/${script}" ] && pass "Executable: ${script}" || { warn "Not executable: ${script}"; errors=$((errors+1)); }
  done
  [ -f "${REPO_DIR}/halo-regression-dashboard.py" ] && pass "Python dashboard present" || { warn "Missing dashboard"; errors=$((errors+1)); }
  [ -f "${REPO_DIR}/AGENTS.md" ] && pass "AGENTS.md present" || { warn "Missing AGENTS.md"; errors=$((errors+1)); }
  if [ "$errors" -eq 0 ]; then
    echo -e "${GREEN}═══ All checks passed! ═══${NC}"
  else
    echo -e "${YELLOW}═══ ${errors} issue(s) found ═══${NC}"
  fi
}

# ─── Print usage ───
print_usage() {
  echo ""
  echo "════════════════════════════════════════════════════"
  echo "  Grok-Halo is installed!"
  echo "════════════════════════════════════════════════════"
  echo ""
  echo "Quick Start:"
  echo "  bash grok-halo-runner.sh              # build loop"
  echo "  bash halo-passk.sh                    # reliability testing"
  echo "  python3 halo-regression-dashboard.py --help  # dashboard"
  echo "  grok goal 'implement feature X with halo-build skill'"
  echo ""
  echo "Grok Build:"
  echo "  grok -p 'prompt'         # headless mode"
  echo "  grok goal 'task'         # goal mode"
  echo "  grok spawn <n>           # parallel subagents"
  echo "════════════════════════════════════════════════════"
}

# ═══════════ MAIN ═══════════
echo "════════════════════════════════════════════════════"
echo "  Grok-Halo Installer — ${REPO_DIR}"
echo "════════════════════════════════════════════════════"

if [ "$MODE" = "--verify-only" ]; then
  verify
  exit 0
fi

install_grok
create_dirs
write_skill_halo_build
write_skill_halo_verify
write_skill_halo_init
write_skill_halo_handoff
write_agents_md
write_state_md
make_executable
verify
print_usage
echo ""
echo -e "${GREEN}Done. Grok-Halo installed at ${REPO_DIR}${NC}"
