---
name: halo-init
description: Deep codebase study, adversarial grill, risk assessment, story backlog generation, config bootstrapping. Run FIRST on any new project. Uses Grok Heavy deep reasoning + parallel subagents for multi-angle analysis.
allowed-tools: Read, Grep, Shell, ListDir, Skill
triggers: ["user"]
argument-hint: '<project-directory>'
model: grok-heavy
---

# Halo Init — Project Onboarding & Backlog Generation

**Voice**: Dark. Direct. Evidence-first.
**First command on any new project.** If `STATE.md` exists, ask before overwriting.

## /goal Checklist

- [ ] Deep study: codebase, git history, architecture, dependencies, coverage
- [ ] Parallel deep-dive: 3 subagents analyzing different dimensions simultaneously
- [ ] Adversarial grill: 6 mandatory questions (don't skip — these are the foundation)
- [ ] Risk assessment: secrets, CVEs, rate limiting, auth, denylist paths
- [ ] Prerequisites verification: test runner, lint, build, deploy
- [ ] Story backlog generation with testable acceptance criteria
- [ ] Config bootstrapping: AGENTS.md, HALO.md, halo-budget.md, STATE.md
- [ ] Benchmark baseline verification ≥ 80/100
- [ ] Grok Dashboard registration

---

## Step 1: Deep Study (Parallel Subagent Triangulation)

Three analysis angles — fire in parallel:

```bash
# Subagent 1: Structure & Architecture
grok spawn 1 --worktree ".halo/worktrees/init-structure" '
Analyze the project structure deeply:
1. Read all config files (package.json, Cargo.toml, pyproject.toml, Makefile, Dockerfile)
2. Map the directory tree — monorepo? packages? src/? 
3. Identify framework: Next.js, Express, Flask, FastAPI, Django, Rails?
4. Identify architecture pattern: MVC, microservices, serverless, monolith?
5. List all entry points
6. Count files by type
Output: JSON to .halo/analysis/structure.json
'

# Subagent 2: Git History & Patterns  
grok spawn 1 --worktree ".halo/worktrees/init-git" '
Deep git analysis:
1. git log --oneline --since="6 months ago" | awk "{print \$2}" | sort | uniq -c | sort -rn | head -20
2. git shortlog -sn | head -10 (contributors)
3. git log --format="%H %s" --since="1 month ago" (recent changes)
4. git diff --stat HEAD~100..HEAD (churn hotspots)
5. git ls-files | xargs wc -l | sort -rn | head -20 (largest files)
6. Identify active/inactive areas, churn patterns, merge conflicts
Output: JSON to .halo/analysis/git-history.json
'

# Subagent 3: Dependencies & Vulnerabilities
grok spawn 1 --worktree ".halo/worktrees/init-deps" '
Full dependency and security audit:
1. List all dependencies (direct + transitive)
2. Check for known CVEs (open cve advisories)
3. Outdated dependency count
4. Lockfile exists? Consistent?
5. Any deprecated packages?
6. Check for hardcoded secrets in git history: git log -p -S "api_key\|password\|secret\|token\|credential" --all | head -50
Output: JSON to .halo/analysis/deps-security.json
'
```

Wait for all three. Merge results into `.halo/analysis/project-study.json`.

### Additional Structural Checks

```bash
# Test coverage
find . -name "*.test.*" -o -name "*.spec.*" -o -name "__tests__" | wc -l
echo "Test files: $(wc -l)"

# Config files
ls package.json Cargo.toml pyproject.toml Makefile Dockerfile 2>/dev/null

# Architecture detection
ls -d src/*/ 2>/dev/null || ls -d packages/*/ 2>/dev/null || ls -d app/*/ 2>/dev/null

# TypeScript? Python? Go? Rust?
ls tsconfig.json pyproject.toml go.mod Cargo.toml 2>/dev/null

# CI/CD
ls .github/workflows/ .gitlab-ci.yml Jenkinsfile circleci/config.yml 2>/dev/null
```

---

## Step 2: Adversarial Grill (6 QUESTIONS — DO NOT SKIP)

**Ask all six.** Do not assume defaults. Record answers in `STATE.md` → User Decisions.

1. **"Your PRD/README mentions X, but the codebase shows Y (evidence attached). Which takes priority for this session?"**

2. **"I found Z open CVEs in your dependencies (list attached). Fix these first before feature work, or defer?"**

3. **"What's the deploy target?** (Vercel, Netlify, Docker, k8s, bare metal, AWS, GCP, Azure) **And what's the PRODUCTION vs PREVIEW distinction?"**

4. **"What's the test framework and can I assume it works?** `npm test` / `pytest` / `cargo test` actually runs and PASSES? If not, which tests are known-broken?"

5. **"Any files or directories I should NEVER touch?** Beyond the standard denylist (auth/, payments/, secrets/), any project-specific untouchables?"

6. **"What's the session budget?** (Daily token cap, max cycles, max deploy checkpoints). **And what's your risk tolerance?** (Safe-only, semi-autonomous with approvals, or full autonomy on preview?)"

---

## Step 3: Risk Assessment

```bash
# Secrets scan
git log -p -S 'api_key' --all | head -20
git log -p -S 'BEGIN RSA PRIVATE KEY' --all | head -20
git log -p -S 'eyJ' --all | head -20  # JWT tokens

# Node-specific
grep -r "process\.env" --include="*.js" --include="*.ts" | grep -v "node_modules" | head -20
find . -name ".env" -o -name ".env.local" -o -name ".env.production" | grep -v node_modules

# Python-specific
grep -r "os\.environ\[" --include="*.py" | head -10
find . -name ".env" -o -name "secrets.yaml" | grep -v __pycache__

# Dependency health
npm outdated 2>/dev/null || pip list --outdated 2>/dev/null || cargo outdated 2>/dev/null
```

Output risk report to `.halo/analysis/risk-assessment.json`.

---

## Step 4: Prerequisites Verification

```bash
#!/bin/bash
FAILS=0

# Verify each prerequisite tool exists and works
for cmd in git node npm python3; do
  if command -v $cmd &>/dev/null; then
    echo "✓ $cmd: $(command -v $cmd)"
  else
    echo "✗ $cmd: NOT FOUND"
    FAILS=$((FAILS+1))
  fi
done

# Verify test runner
TEST_CMD=$(jq -r '.scripts.test // "echo no-test"' package.json 2>/dev/null)
echo "Test command: $TEST_CMD"

# Verify build
BUILD_CMD=$(jq -r '.scripts.build // "echo no-build"' package.json 2>/dev/null)
echo "Build command: $BUILD_CMD"

if [ $FAILS -gt 0 ]; then
  echo "PREREQUISITES_FAILED: $FAILS tools missing"
  exit 1
fi
```

---

## Step 5: Generate Story Backlog

From the PRD/design docs + adversarial grill answers, generate stories in `STATE.md` → Build Backlog.

### Acceptance Criteria Quality Gate

Every criterion MUST pass the four-property test. Use structured criteria generation:

```bash
# Generate backlog (Grok Heavy reasoning)
grok goal \
  --model heavy \
  --worktree ".halo/worktrees/init-backlog" \
  "Generate story backlog from project study (.halo/analysis/) and grill answers (STATE.md → User Decisions).

For each story:
- ID, title, priority (high/medium/low)
- Dependencies (none or other story IDs)
- Acceptance criteria (3-8, ALL testable — observable, binary-verifiable, test-mapped, specific)
- Estimated implementation tokens
- Risk level

Write to STATE.md → Build Backlog.

CRITICAL: Every criterion must be testable. Use the weasel-word filter:
- NO: 'user-friendly', 'intuitive', 'modern', 'clean', 'fast', 'performant', 'robust', 'seamless', 'smooth', 'reliable', 'scalable', 'good', 'simple'
- YES: 'Login completes within 200ms at p95', 'Form shows validation error for empty email field', 'API returns 401 for unauthenticated requests'
"
```

---

## Step 6: Config Bootstrapping

Generate all 4 config files:

```bash
# Write STATE.md with project profile
echo "Project profile detected: <language>/<framework>/<package-manager>/<test-runner>" >> STATE.md

# Write AGENTS.md with project-specific rules
echo "Denylist paths: auth/ payments/ secrets/ infra/ migrations/ .env*" >> AGENTS.md

# Write halo-budget.md with threshold alignment
echo "Daily token cap: <from grill answer>" >> halo-budget.md

# Write HALO.md with model settings
echo "Primary model: grok-heavy" >> HALO.md
```

Save all configs:

```
Project profile:
  Language: <detected>
  Framework: <detected>
  Test runner: <detected>
  Package manager: <detected>
  Build command: <detected>
  Deploy target: <from grill>
```

---

## Step 7: Benchmark Baseline

```bash
# Run initial benchmark
bash grok-tests/benchmark.sh > .halo/evidence/benchmark-baseline.txt

# Extract score
SCORE=$(grep "Total" .halo/evidence/benchmark-baseline.txt | awk '{print $NF}')
if [ "$SCORE" -lt 80 ]; then
  echo "BENCHMARK_BELOW_THRESHOLD: $SCORE/100 — INVESTIGATE"
fi
```

### Benchmark Dimensions (10-dim → tracked in `.halo/passk/`)

1. Git repo initialized ✓
2. Package manager lockfile exists ✓  
3. Test runner works (exit 0 on known-good) ✓
4. Build succeeds ✓
5. Lint passes ✓
6. AGENTS.md exists ✓
7. HALO.md exists ✓
8. STATE.md has ≥ 5 stories ✓
9. halo-budget.md has caps ✓
10. `.grok/skills/` populated ✓

Minimum: **80/100** to proceed.

---

## Step 8: Dashboard Registration

```bash
grok dashboard register-project \
  --name "$(jq -r '.name' package.json)" \
  --language "$PROJECT_LANG" \
  --framework "$PROJECT_FRAMEWORK" \
  --ready L2 \
  --benchmark "$SCORE"/100 \
  --stories "$STORY_COUNT"
```

---

## Exit: Ready State

When all 8 steps complete:
- `STATE.md` STATUS set to `ACTIVE`
- `STATE.md` → Build Backlog has ≥ 5 stories with testable acceptance criteria
- `STATE.md` → Project Profile fully filled
- `STATE.md` → User Decisions populated from grill
- `STATE.md` → Readiness set to L2 (Assisted)
- Dashboard registered
- Benchmark baseline ≥ 80/100

**The loop is ready to run.** Start with:

```bash
grok goal --model heavy "halo-build S001"
```
