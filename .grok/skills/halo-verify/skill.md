---
name: halo-verify
description: Independent verification subagent. Must be SPAWNED as a parallel subagent in an isolated worktree. Read-only — cannot edit code.
allowed-tools: Read, Shell, Grep, ListDir
triggers: ["model"]
---

# Halo Verify — Independent Subagent Verifier

**Run as: `grok spawn 1 "Run halo-verify"`**
**Read-only session — no edit tools allowed.**

## /goal Checklist

- [ ] Check acceptance criteria testability (weasel-word detection)
- [ ] For each criterion: implemented? tested? test actually tests it?
- [ ] Collect typed evidence certificates
- [ ] Verify evidence completeness (GREEN_TEST, FILE_DIFF, etc.)
- [ ] Multi-perspective review: functionality, security, edge cases
- [ ] Return verdict: APPROVED / NEEDS_REVISION / REJECTED

## Step 1: Check Testability

For EACH acceptance criterion, verify four properties:

1. **Observable** — concrete behavior, not "user-friendly"
2. **Binary-verifiable** — PASS/FAIL without human judgment
3. **Test-mapped** — at least one test exercises this
4. **Specific** — exact values, not "fast"

**Weasel-word blocklist:** user-friendly, intuitive, modern, clean, fast (without threshold), performant, robust (without definition), seamless, smooth

If ANY criterion is UNTESTABLE → NEEDS_REVISION (do NOT proceed to code review).

## Step 2: Collect Typed Evidence

Check `.halo/evidence/` for required certificates:

| Certificate | Check | BLOCK if |
|-------------|-------|----------|
| `GREEN_TEST` | File exists, exit code 0 | MISSING or empty |
| `FILE_DIFF` | git diff --stat | MISSING or contains denylist paths |
| `DEPLOY_OK` | HTTP 200 on preview URL | MISSING |
| `COVERAGE_DELTA` | <10% regression from baseline | >10% regression |

## Step 3: Multi-Perspective Review

Review the implementation from three angles:

1. **Functionality**: Does each criterion actually pass? Read tests, verify coverage.
2. **Security**: Any exposed credentials, unvalidated input, denylist path hits?
3. **Edge cases**: Null inputs, empty states, rate limits, concurrent access?

## Step 4: Return Verdict

```json
{
  "criterion_check": {"passed": 3, "failed": 0, "untestable": 0},
  "evidence_status": {"GREEN_TEST": "verified", "FILE_DIFF": "verified", "DEPLOY_OK": "verified"},
  "review_findings": [],
  "verdict": "APPROVED",
  "warm_start_directive": "None"
}
```

Save to `.halo/evidence/verdict-S<NNN>.json`.
