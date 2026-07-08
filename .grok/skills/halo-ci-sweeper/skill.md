---
name: halo-ci-sweeper
description: CI failure detective — scans CI logs, correlates with recent changes, surfaces root causes.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["user"]
---

# Halo CI Sweeper — CI Failure Detective

## /goal Checklist

- [ ] Fetch CI logs (GitHub Actions, GitLab CI, CircleCI)
- [ ] Scan for failure patterns correlated with recent changes
- [ ] Cross-reference with STATE.md failure patterns
- [ ] Recommend fix or escalate

## Detection Patterns

| Pattern | Log Signal | Action |
|---------|-----------|--------|
| Test regression | "FAILED" in test step | Check git log for recent changes |
| Lint new errors | "error" in lint step | Check .eslintrc / tsconfig changes |
| Build breakage | "exit code 1" in build step | Check dependency changes |
| Timeout | "timed out" | Check for infinite loops / resource leaks |
| Deploy failure | "deploy failed" | Check platform status + env changes |

## Report

Append findings to `.halo/insights/failures/`.
