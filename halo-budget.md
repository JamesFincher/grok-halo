# Halo Budget — Economic Governance
# All costs in approximate tokens or ACU-equivalent units.

## Per-Cycle Budget
SoftLimit: 500000    # Warning at this
HardLimit: 1000000   # Hard stop at this

## Thresholds
DenialOfWalletThreshold: 3      # Red signals before PAUSE
VerifierRejectionThreshold: 0.80  # >80% rejection rate = problem signal
DeployStarvationThreshold: 5      # 5 cycles with no deploy = problem

## Cost Red Flags (Graduated)
# Each signal moves from WARNING → PAUSE → EMERGENCY_PAUSE

signals:
  token_overrun:
    warning: 600000
    pause: 800000
    emergency: 1000000
  cycle_overrun:
    warning: 10
    pause: 20
    emergency: 30
  verifier_rejection_rate:
    warning: 0.50
    pause: 0.70
    emergency: 0.85
  cost_escalation:
    warning: 0.10   # 10% increase in 3-cycle avg
    pause: 0.25
    emergency: 0.50
  one_story_death_spiral:
    warning: 3      # attempts on same story
    pause: 5
    emergency: 8
  denial_of_wallet:
    warning: 2      # red signals this cycle
    pause: 3
    emergency: 5

## Budget Check Protocol
# Step 1: Read current spend from .halo/passk/running-total
# Step 2: Compute 3-cycle moving average
# Step 3: Check all 6 signals
# Step 4: If any EMERGENCY → halt, log to .halo/insights/failures/
# Step 5: If any PAUSE → log warning, request human check
# Step 6: Economic Circuit Breaker integration: compare running total vs thresholds
