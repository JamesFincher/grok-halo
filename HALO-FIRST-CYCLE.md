# HALO-FIRST-CYCLE.md — Bootstrap Your First Grok-Halo Build

> The chicken-and-egg problem: Grok-Halo's warm-start loop reads from
> `.halo/scores/`, `.halo/trajectories/`, and `.halo/evidence/` — but all
> are empty until the first real build cycle runs. This document gives you
> the exact commands to bootstrap. No theory. No vibes.

## Prerequisites

Before your first cycle:

```bash
# 1. Verify Hermes Agent is installed
hermes --version

# 2. Verify Grok Build skills are accessible
ls .grok/skills/halo-build.yaml 2>/dev/null && echo "Skills ready" || echo "Run setup-grok-halo.sh first"

# 3. Make sure you have a git repo with a PRD
git status
ls PRD.md 2>/dev/null || ls design.md 2>/dev/null || echo "Need design docs"
```

## Bootstrap Checklist

Before the first real cycle:

- [ ] `grok halo-init` has been run on a real project
- [ ] `STATE.md` STATUS is `ACTIVE` (not `PAUSED` or template)
- [ ] Human setup checklist is complete (deploy platform, auth, env vars)
- [ ] At least one story exists in the backlog
- [ ] Budget caps in `halo-budget.md` are set to real values (not template defaults)
- [ ] `.grok/skills/` contains all build skills

## First Cycle — Step by Step

### Step 1: Initialize the project

```bash
# Install Grok-Halo config files into your project directory
cp -r /path/to/grok-halo/* /path/to/your/project/
cd /path/to/your/project/

# Verify the files landed
ls -la AGENTS.md HALO.md STATE.md halo-budget.md .gitignore
```

### Step 2: Read the state file

```bash
# Confirm STATUS is ACTIVE
grep "STATUS:" STATE.md
```

### Step 3: Run the budget gate pre-check

```bash
# The budget subagent checks spend caps, trajectory, and denial-of-wallet
grok skill:budget
# Expected output: "All green. Proceed." or "PAUSE: <signal name>"
```

### Step 4: Read the current story backlog

```bash
# See what's pending and pick the next story
grep -A 5 "Pending" STATE.md
```

### Step 5: Start the first build cycle

```bash
# This triggers: plan → TDD → implement → test → verify → deploy → critique
grok halo-build
```

### Step 6: Background the build loop for continuous operation

```bash
# For unattended runs — the loop keeps going until backlog is done
nohup grok halo-build --continuous > halo-run-log.md 2>&1 &
```

## What the First Cycle Produces

When the first real Grok Build cycle runs, it produces ALL of these simultaneously:

1. **Evidence** → `.halo/evidence/test-output-S001.txt`, `deploy-S001.txt`
2. **Score** → `.halo/scores/S001.json` (six-dimension scoring with `warm_start_directive`)
3. **Insight** → `.halo/insights/I-001.json` (ACU estimate, cycle size, knowledge items)
4. **Trajectory** → `.halo/trajectories/GT-001.json` (if APPROVED + DEPLOYED)
5. **Score index** → `.halo/scores/index.json` updated with first real entry
6. **Insight index** → `.halo/insights/index.json` updated with first real feedback
7. **Trajectory index** → `.halo/trajectories/index.json` starts the golden set

After cycle 1: all subsystems have real data.
After cycle 3: warm-start directives begin compounding.
After cycle 5-10: trajectory drift detection becomes meaningful.

## What NOT to Do

- **Do NOT seed fake production data.** The system explicitly needs REAL cycle data.
  Fake scores, fake trajectories, or fake insights would poison the warm-start loop
  with synthetic patterns that don't match real Grok Build behavior.
- **Do NOT skip the warm-start period.** The first 3 cycles are cold starts by design.
  The build loop handles this. Forcing warm-start data prematurely breaks the
  calibration signal.
- **Do NOT manually edit `.halo/` data files.** Let the build loop populate them.
  Manual edits create inconsistencies that the verifier cannot validate.

## The Calibration Phase

After 10-20 real build cycles, the `.halo/` subsystems will contain enough
production data to:

- Detect real failure patterns (via accumulated scores + critiques)
- Provide meaningful warm-start directives (via six-dimension trends)
- Enable trajectory drift detection (via 3+ golden trajectories)
- Flag regression in specific dimensions (via rolling averages)

Until then, the system is in calibration phase: the architecture is complete
but the prediction layers are untrained.

## Quick Reference

```bash
grok halo-init          # First-run project study + backlog generation
grok halo-build         # Start a single build cycle
grok halo-build -c      # Continuous loop mode
grok skill:verifier     # Run verifier only
grok skill:budget       # Run economic gate pre-check
cat STATE.md            # Check status, backlog, deployments
cat halo-run-log.md     # Check recent cycle history
```
