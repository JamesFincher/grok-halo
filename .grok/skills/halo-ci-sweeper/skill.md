---
name: halo-ci-sweeper
description: CI/CD failure detective. Scans CI logs from GitHub Actions/GitLab CI/CircleCI, correlates failures with recent changes, cross-references failure pattern library, recommends fix or escalates.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["user", "cron"]
model: grok-build
---

# Halo CI Sweeper — CI/CD Failure Detective

**Purpose**: When CI breaks, don't guess — sweep. Correlate failures with code changes, cross-reference the failure pattern library, and surface root causes with specific fix recommendations.

## /goal Checklist

- [ ] Fetch CI logs from active provider (GitHub Actions, GitLab CI, CircleCI)
- [ ] Parse failure signals from logs
- [ ] Correlate with recent commits (git log since last green build)
- [ ] Cross-reference with STATE.md → Failure Patterns
- [ ] Cross-reference with `.halo/insights/failures/` pattern library
- [ ] Recommend fix with specific file/line/suggestion
- [ ] Register finding on Grok Dashboard

---

## Step 1: Detect CI Provider

```bash
#!/bin/bash
# Auto-detect CI system
if [ -d .github/workflows ]; then
  CI="github"
  echo "CI: GitHub Actions"
elif [ -f .gitlab-ci.yml ]; then
  CI="gitlab"
  echo "CI: GitLab CI"
elif [ -f .circleci/config.yml ]; then
  CI="circleci"
  echo "CI: CircleCI"
else
  echo "CI: UNKNOWN — no config files found"
  exit 1
fi
```

---

## Step 2: Fetch CI Logs

### GitHub Actions

```bash
gh run list --limit 5 --json status,conclusion,headBranch,headSha,displayTitle,databaseId \
  | jq '.[] | select(.conclusion == "failure")'

# Fetch failed run logs
FAILED_RUN=$(gh run list --limit 1 --status failure --json databaseId | jq -r '.[0].databaseId')
gh run view "$FAILED_RUN" --log > .halo/insights/failures/ci-run-${FAILED_RUN}.log
```

### GitLab CI

```bash
# Requires GITLAB_TOKEN + project ID
curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
  "https://gitlab.com/api/v4/projects/$PROJECT_ID/pipelines?status=failed&per_page=1" \
  | jq '.[0]'

curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
  "https://gitlab.com/api/v4/projects/$PROJECT_ID/pipelines/$PIPELINE_ID/jobs" \
  | jq '.[] | select(.status == "failed") | {name, web_url, failure_reason}'
```

### CircleCI

```bash
# Requires CIRCLECI_TOKEN
curl -s -H "Circle-Token: $CIRCLECI_TOKEN" \
  "https://circleci.com/api/v2/project/gh/$ORG/$REPO/pipeline?status=failed" \
  | jq '.items[0]'
```

---

## Step 3: Failure Pattern Matching

```bash
#!/bin/bash
LOG_FILE=".halo/insights/failures/ci-run-${FAILED_RUN}.log"

# Known failure patterns — scored by frequency in pattern library
declare -A PATTERNS=(
  ["test_regression"]="FAILED in test step"
  ["lint_error"]="error.*in lint step"
  ["build_break"]="exit code 1.*in build step"
  ["type_error"]="TS[0-9]+|type.*is not assignable"
  ["timeout"]="timed out|TIMEOUT"
  ["deploy_failure"]="deploy failed|Failed to deploy"
  ["dependency_conflict"]="ERESOLVE|unmet peer dependency"
  ["env_missing"]="environment variable.*not set"
  ["oom"]="killed|OOM|out of memory"
  ["flake"]="failing.*retry|intermittent"
)

for pattern in "${!PATTERNS[@]}"; do
  MATCHES=$(grep -ci "${PATTERNS[$pattern]}" "$LOG_FILE" 2>/dev/null || echo 0)
  if [ "$MATCHES" -gt 0 ]; then
    echo "MATCHED: $pattern ($MATCHES occurrences)"
  fi
done
```

---

## Step 4: Correlate with Changes

```bash
# Find commits since last green build
LAST_GREEN=$(gh run list --limit 20 --status success --json headSha,databaseId | jq -r '.[0].headSha')
LAST_FAIL=$(git rev-parse HEAD)

echo "Scanning changes: $LAST_GREEN..$LAST_FAIL"
git log --oneline "$LAST_GREEN..$LAST_FAIL"

# Changed files
CHANGED_FILES=$(git diff --name-only "$LAST_GREEN..$LAST_FAIL")

# Map failures to changed files
echo "Changed files in this window:"
echo "$CHANGED_FILES"

for file in $CHANGED_FILES; do
  if grep -q "$(basename $file)" "$LOG_FILE" 2>/dev/null; then
    echo "CORRELATED: $file appears in failure logs"
  fi
done
```

---

## Step 5: Fix Recommendation

```bash
#!/bin/bash
RECOMMENDATION=".halo/insights/failures/recommendation-${FAILED_RUN}.md"

cat > "$RECOMMENDATION" << EOF
# CI Failure Analysis — Run $FAILED_RUN

**CI Provider**: $CI
**Failed Run**: https://github.com/$(git remote get-url origin | sed 's/.*github.com[:\/]\(.*\).git/\1/')/actions/runs/$FAILED_RUN
**Detected**: $(date -u +%Y-%m-%dT%H:%M:%SZ)
**Commits in window**: $(git log --oneline "$LAST_GREEN..$LAST_FAIL" | wc -l)

## Matched Patterns

EOF

for pattern in "${!MATCHES[@]}"; do
  echo "- **$pattern**: ${MATCHES[$pattern]} occurrences" >> "$RECOMMENDATION"
done

echo "" >> "$RECOMMENDATION"
echo "## Correlated Files" >> "$RECOMMENDATION"

for file in $CORRELATED; do
  echo "- $file" >> "$RECOMMENDATION"
done

echo "" >> "$RECOMMENDATION"
echo "## Recommended Actions" >> "$RECOMMENDATION"

# Per-pattern recommendations
case "$DOMINANT_PATTERN" in
  test_regression)
    echo "1. Revert the most recent commit touching test files" >> "$RECOMMENDATION"
    echo "2. Run test suite locally to confirm" >> "$RECOMMENDATION"
    echo "3. Check if test expectations changed but implementation didn't" >> "$RECOMMENDATION"
    ;;
  build_break)
    echo "1. Check dependency changes in $CHANGED_FILES" >> "$RECOMMENDATION"
    echo "2. Run 'npm install' / 'pip install -r requirements.txt' to verify" >> "$RECOMMENDATION"
    echo "3. Check build script for syntax errors" >> "$RECOMMENDATION"
    ;;
  type_error)
    echo "1. Run 'npx tsc --noEmit' locally" >> "$RECOMMENDATION"
    echo "2. Check for mismatched types in changed files" >> "$RECOMMENDATION"
    echo "3. Verify tsconfig.json wasn't accidentally modified" >> "$RECOMMENDATION"
    ;;
  timeout)
    echo "1. Check for infinite loops in new code" >> "$RECOMMENDATION"
    echo "2. Increase CI timeout if new feature legitimately needs more time" >> "$RECOMMENDATION"
    echo "3. Check for resource leaks (unclosed connections, large data loads)" >> "$RECOMMENDATION"
    ;;
  *)
    echo "1. Review full CI logs at the run URL above" >> "$RECOMMENDATION"
    echo "2. Run failing step locally with verbose flags" >> "$RECOMMENDATION"
    echo "3. Check if failure is environmental (CI-specific) or reproducible" >> "$RECOMMENDATION"
    ;;
esac

# Cross-reference with failure pattern library
if [ -f STATE.md ]; then
  echo "" >> "$RECOMMENDATION"
  echo "## Prior Occurrences (from Failure Pattern Library)" >> "$RECOMMENDATION"
  grep -A 3 "Pattern: $DOMINANT_PATTERN" STATE.md >> "$RECOMMENDATION" 2>/dev/null || \
    echo "- No prior occurrences found" >> "$RECOMMENDATION"
fi

echo "Recommendation saved: $RECOMMENDATION"
```

---

## Step 6: Register & Auto-Fix (Optional)

```bash
# Register on dashboard
grok dashboard register-ci-failure \
  --run "$FAILED_RUN" \
  --patterns "$(echo ${!MATCHES[@]})" \
  --recommendation "$RECOMMENDATION"

# If confidence high and fix is straightforward, propose auto-fix
if [ "$AUTO_FIX_SAFE" = "true" ]; then
  grok goal --model grok-build \
    "Apply CI fix: $DOMINANT_PATTERN. Recommendation in $RECOMMENDATION. 
     Create PR with fix. Do NOT merge — mark for human review."
fi
```

---

## Detection Pattern Reference

| Pattern | Log Signal | Severity | Typical Root Cause |
|---------|-----------|----------|-------------------|
| Test regression | `FAILED` in test output | HIGH | Code change broke existing test |
| Lint error | `error` in lint step | MEDIUM | New eslint/tsconfig rule, or code violation |
| Build break | `exit code 1` in build | CRITICAL | Dependency change, build script error |
| Type error | `TS[0-9]+` | MEDIUM | Type mismatch, tsconfig change |
| Timeout | `timed out`, `TIMEOUT` | HIGH | Infinite loop, resource leak |
| Deploy failure | `deploy failed` | CRITICAL | Platform issue, env change, auth |
| Dependency conflict | `ERESOLVE`, `unmet peer` | MEDIUM | npm/pip resolution failure |
| Env missing | `environment variable` | CRITICAL | CI config change, secret rotation |
| OOM | `killed`, `out of memory` | HIGH | Memory leak, large test data |
| Flaky test | `intermittent`, retry pass | LOW | Race condition, timing dependency |

---

## Integration

```bash
# Manual sweep
grok goal --skill halo-ci-sweeper "Check CI for recent failures"

# Cron sweep (every 15 min)
# hermes cron create --name ci-sweeper --schedule "*/15 * * * *" \
#   --skill halo-ci-sweeper "Sweep CI for failures"

# Post-push auto-sweep
# In .github/workflows/halo.yml:
#   - name: Sweep CI on failure
#     if: failure()
#     run: grok goal --skill halo-ci-sweeper "Analyze this CI failure: $GITHUB_RUN_ID"
```
