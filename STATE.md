# State — Grok-Halo Runtime State
# Managed by grok-halo-runner.sh. Do NOT edit STATUS manually unless escalating.

STATUS: PAUSED          # ACTIVE | PAUSED | COMPLETE | ESCALATED
STORY_CURSOR: 0          # Index of current story in backlog
CYCLE: 0                 # Completed cycles this run
LAST_ACTIVE: 2026-07-08T07:00:00Z

## Story Backlog
Stories:
  - id: S1
    title: "Initial Setup"
    status: pending       # pending | active | done | blocked
    acceptance_criteria:
      - "Setup script installs Grok Build"
      - "Skills directory created"
      - "First cycle runs without errors"

## Cycle History
Cycles:
  - cycle: 0
    story: S1
    result: pending
    score: null

## Failure Patterns
FailurePatterns: []
# Format:
# - pattern: "No space left on device"
#   count: 2
#   last_seen: "2026-07-01T08:00:00Z"
#   mitigation: "Run df -h; clean docker images"

## Warm-Start Critiques
WarmStartCritiques: []
# Last 3 post-cycle critiques, oldest first. Managed by build loop.
