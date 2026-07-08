# Halo Configuration
# Grok-native settings for the autonomous build loop.

## Model
model: grok-build-0.1          # Grok Build default
fallback_model: grok-3-latest  # Fallback for simple tasks

## Parallelism
max_subagents: 4               # Max parallel subagent spawns
subagent_timeout: 300          # Seconds before subagent kill
worktree_isolation: true       # Each subagent gets separate git worktree

## Economic Governance
max_cycles: 50                 # Hard cap per run
per_cycle_token_budget: 500000 # Approx token limit per cycle
denial_of_wallet_threshold: 3  # Red signals before EMERGENCY PAUSE
moving_average_window: 3       # Cycles for cost trajectory

## Denylist
denylist:
  - "**/auth/**"
  - "**/payments/**"
  - "**/secrets/**"
  - "**/infra/**"
  - "**/migrations/**"
  - "**/*.env*"
  - "**/security/**"

## Trajectory
trajectory_drift_threshold: 0.30  # Ratio divergence before PAUSE
golden_trajectory_count: 5       # Keep last N golden trajectories

## Scoring
score_dimensions:
  - tool_selection
  - argument_extraction
  - result_utilization
  - error_recovery
  - plan_coherence
  - task_completion
