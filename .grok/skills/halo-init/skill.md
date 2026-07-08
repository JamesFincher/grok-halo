---
name: halo-init
description: Deep codebase study, adversarial grill, risk assessment, and story backlog generation. Run FIRST on any new project.
allowed-tools: Read, Grep, Shell, ListDir
triggers: ["user"]
argument-hint: <project-directory>
---

# Halo Init — Project Onboarding

## /goal Checklist

- [ ] Study codebase deeply (structure, git log, coverage, architecture patterns)
- [ ] Grill user with adversarial questions
- [ ] Assess risks (secrets, CVEs, rate limiting, auth)
- [ ] Verify prerequisites (test runner, lint, build system, deploy)
- [ ] Generate story backlog with testable acceptance criteria
- [ ] Generate AGENTS.md and HALO.md
- [ ] Verify benchmark baseline ≥ 80/100

## Step 1: Deep Study

Read the full project structure. Do not stop at surface level — look for:

```bash
# Git patterns
git log --oneline --since="6 months ago" | awk '{print $2}' | sort | uniq -c | sort -rn | head -10
# Test coverage
find . -name "*.test.*" -o -name "*.spec.*" -o -name "__tests__" | wc -l
# Architecture detection
ls -d src/*/ 2>/dev/null || ls -d packages/*/ 2>/dev/null
# Config files
ls package.json Cargo.toml pyproject.toml composer.json 2>/dev/null
```

## Step 2: Adversarial Grill

Ask the user these questions before generating any backlog:

1. "Your PRD mentions X, but your codebase has Y — which takes priority?"
2. "I see Z open CVEs in your dependencies. Should I fix those first?"
3. "What's the deploy target? (Vercel, Netlify, Docker, k8s, bare metal)"
4. "What's the test framework and can I assume it works?"
5. "Any files or directories I should NEVER touch?"
6. "What's the budget for this session? (token/ACU limit)"

## Step 3: Risk Assessment

Check for:

- Hardcoded secrets in git history: `git log -p -S 'api_key' --all | head -20`
- Outdated dependencies: check for critical CVEs
- Missing rate limiting on API endpoints
- Unauthenticated endpoints

**Do NOT duplicate Devin's Security Swarm or DeepWiki.** If those are available, rely on them instead.

## Step 4: Generate Backlog

Each story must have acceptance criteria with ALL four testability properties:
- **Observable** — concrete system behavior, not subjective quality
- **Binary-verifiable** — PASS/FAIL without human judgment
- **Test-mapped** — at least one test exercises this criterion
- **Specific** — exact values, thresholds, named components

Write stories to `STATE.md`.

## Step 5: Generate Config

- `AGENTS.md` with project-specific rules
- `HALO.md` with budget, denylist, model settings
- `halo-budget.md` with threshold alignment
