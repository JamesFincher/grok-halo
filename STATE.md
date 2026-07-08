# Halo State — Grok-Halo Build

STATUS: ACTIVE
<!-- Valid values: ACTIVE | PAUSED | HANDOFF_WAIT | COMPLETE
     HANDOFF_WAIT = a story is in flight on a managed cloud session;
                    the loop pauses without hard-stopping. -->

Last run: never
Readiness: L2 — Assisted (build + test + verify + deploy checkpoints)
Model: grok-build-0.1
Cycle count: 0
Total tokens spent: 0

## Human Setup Status

<!-- Checked by every build cycle. Halo will not proceed if any REQUIRED
     item is incomplete. Populated by first run study. -->

### Required
- [ ] Git repo initialized
- [ ] Package manager lockfile exists
- [ ] PRD or design docs exist in repo
- [ ] Budget caps configured (halo-budget.md)
- [ ] `.grok/skills/` directory exists with build skills

### Platform-Specific
- [ ] _(populated by init based on detected platform)_

### Project-Specific
- [ ] _(populated by init for env vars, DB setup, API keys, etc.)_

## Project Profile

<!-- Filled in by first-run study. -->

- **Project name**: —
- **Language**: —
- **Framework**: —
- **Test runner**: —
- **Package manager**: —
- **Linter**: —
- **CI provider**: —
- **Deployment platform**: —
- **Project maturity**: — _(greenfield / early / established / legacy)_
- **Build command**: —
- **Test command**: —
- **Lint command**: —
- **Deploy command**: —

## User Decisions (from the grill)

<!-- Answers to questions asked during init. These fine-tune the build loop. -->

<!-- Format:
- Q: "Should new features follow the Server Component pattern?"
  A: Yes, follow existing patterns
- Q: "Which auth library should I use?"
  A: NextAuth
-->

## Build Backlog

<!-- Stories parsed from PRD/design docs. Each story has:
     ID, title, status, acceptance criteria, dependencies, attempt count,
     deployment URL.

     Status values: pending | in-progress | testing | verified | deployed
                    | blocked | failed
-->

### Story Status Summary

| Status | Count |
|--------|-------|
| Pending | 0 |
| In Progress | 0 |
| Testing | 0 |
| Verified | 0 |
| Deployed | 0 |
| Blocked | 0 |
| Failed | 0 |
| **Total** | 0 |

### Stories

<!-- Format:
#### S001 — Story Title
- **Status**: pending
- **Priority**: high | medium | low
- **Dependencies**: none | S000, S002
- **Acceptance Criteria**:
  - [ ] Criterion 1
  - [ ] Criterion 2
- **Attempt**: 0 / 3
- **Deployment URL**: —
- **Notes**: —
-->

## Current Story

- **Story ID**: —
- **Status**: idle
- **Started**: —
- **Attempt**: 0 / 3

## Deployment History

| Checkpoint | Story | Commit | Preview URL | Deployed At | Status |
|---|---|---|---|---|---|
| — | — | — | — | — | — |

### Last Known Good Deployment

- **Checkpoint**: —
- **Commit**: —
- **Preview URL**: —
- **Deployed at**: —

## Escalations (waiting on human)

<!-- Format:
### ESC-001 — Short description
- **Story**: S003
- **Reason**: 3 failed verification attempts
- **Details**: Verifier rejected — acceptance criterion 2 not met
- **Action needed**: Human review of specific area
- **Escalated at**: 2026-07-01 14:30 UTC
-->

## Cycle History

| Cycle | Story | Status | Tokens | Critique |
|---|---|---|---|---|
| — | — | — | — | — |

## Post-Run Critique (last 3 cycles)

<!-- The critique is both a log AND an instruction for the next cycle.
     The build loop reads this at the start of each cycle and follows the
     instruction. -->

### Cycle N (most recent)
- Friction: —
- False positives: —
- Adjustment: —
- **Next-cycle instruction**: —
- **Warm-start directive**: —
- **Score dimensions**: ToolSel: _, ArgExt: _, ResUtil: _, ErrRec: _, PlanCoh: _, TaskComp: _

### Cycle N-1
- Friction: —
- False positives: —
- Adjustment: —
- **Next-cycle instruction**: —

### Cycle N-2
- Friction: —
- False positives: —
- Adjustment: —
- **Next-cycle instruction**: —

## Failure Patterns

<!-- Accumulated patterns from stories that failed verification at least once
     before passing. The build loop reads this to proactively avoid known
     pitfalls. -->

<!-- Format:
- **Pattern**: Story type: <type>, Failure: <what failed>, Fix: <what fixed it>
  Severity: low | medium | high
  First seen: S003, Last seen: S007, Recurrence: 2
-->

## Session Insights (last 3 cycles)

| Cycle | ACU Est. | Size | Knowledge Items | Actionable Feedback |
|---|---|---|---|---|
| — | — | — | — | — |

## Human Overrides

<!-- Record any human decisions that overrode the loop. -->

---

Run log: `halo-run-log.md`
Narrative log: `progress.txt`
Budget: `halo-budget.md`
Config: `HALO.md`
Evidence: `.halo/evidence/`
Scores: `.halo/scores/`
Trajectories: `.halo/trajectories/`
