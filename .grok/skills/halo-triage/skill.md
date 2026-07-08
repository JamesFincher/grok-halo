---
name: halo-triage
description: Daily health report — failure scan, pending stories, budget status. Quick check, no building.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["user"]
---

# Halo Triage — Daily Health Report

## /goal Checklist

- [ ] Scan for failures since last report
- [ ] Report pending stories
- [ ] Check budget status
- [ ] Check evidence vault completeness
- [ ] Deliver summary

## Report Format

```markdown
# Halo Triage — YYYY-MM-DD

## Failures
- None since last report

## Backlog
- Total stories: 0
- Pending: 0  |  Active: 0  |  Done: 0  |  Blocked: 0

## Budget
- Current spend: 0 / HardLimit
- Cost trajectory: stable
- Circuit breaker: green

## Evidence Vault
- Total certificates: 0
- Last cycle complete: N/A

## Recommendations
- [ ] Review pending backlog
- [ ] Check budget if approaching limits
```
