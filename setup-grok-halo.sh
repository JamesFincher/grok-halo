#!/usr/bin/env bash
# Setup Grok-Halo — installer script
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}✅${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠️${NC} $1"; }
fail()  { echo -e "${RED}❌${NC} $1"; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "═══════════════════════════════════════════════════"
echo "  Grok-Halo Setup — $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "═══════════════════════════════════════════════════"

info "Checking for Grok Build..."
if command -v grok &>/dev/null; then
  info "Grok Build found: $(grok --version 2>&1 | head -1)"
else
  warn "Installing Grok Build..."
  curl -fsSL https://x.ai/cli/install.sh | bash || fail "Install failed"
  export PATH="$HOME/.local/bin:$PATH"
  command -v grok &>/dev/null || fail "Not in PATH"
  info "Installed: $(grok --version 2>&1 | head -1)"
fi

info "Verifying repo..."
for d in .grok/skills .grok/templates/skills .halo/evidence .halo/scores .halo/trajectories; do
  [ -d "${SCRIPT_DIR}/${d}" ] || { mkdir -p "${SCRIPT_DIR}/${d}"; warn "Created ${d}"; }
done

MISSING=0
for f in AGENTS.md HALO.md STATE.md halo-budget.md README.md; do
  [ -f "${SCRIPT_DIR}/${f}" ] || { warn "MISSING: ${f}"; MISSING=$((MISSING+1)); }
done
[ "$MISSING" -eq 0 ] && info "All core files present" || warn "${MISSING} missing"

SKILL_COUNT=$(find "${SCRIPT_DIR}/.grok/skills" -name "skill.md" 2>/dev/null | wc -l)
info "${SKILL_COUNT} skills installed"

if [ -f "${SCRIPT_DIR}/grok-halo-runner.sh" ]; then
  chmod +x "${SCRIPT_DIR}/grok-halo-runner.sh"
  info "Runner executable"
fi

echo ""
echo "═══════════════════════════════════════════════════"
echo "  READY"
echo "═══════════════════════════════════════════════════"
echo "  cd ${SCRIPT_DIR}"
echo "  grok -p \"\$(cat .grok/skills/halo-init/skill.md)\""
echo "  bash grok-halo-runner.sh"
echo "  bash grok-tests/benchmark.sh ."
echo "═══════════════════════════════════════════════════"
