# HALO First Cycle — Step-by-Step
# How to run your FIRST autonomous build with Grok-Halo.

## Before You Start

- [ ] Grok Build installed (`curl -fsSL https://x.ai/cli/install.sh | bash`)
- [ ] This repo cloned (`git clone ... && cd grok-halo`)
- [ ] Setup complete (`bash setup-grok-halo.sh`)
- [ ] You have a project with:
  - A PRD or requirements document
  - Tests configured (any framework)
  - Git repo initialized

## Step 1: Initialize

```bash
# Interactive mode (recommended for first time):
grok -p "$(cat .grok/skills/halo-init/skill.md)"

# This will:
# - Study your codebase deeply
# - Ask you questions about priorities
# - Generate a story backlog in STATE.md
# - Create project config in HALO.md
```

## Step 2: Configure

Edit `HALO.md` if needed:
- Set max_cycles (default 50)
- Adjust budget thresholds
- Add denylist paths for your project

## Step 3: Run One Cycle Manually

```bash
# Run a single build cycle:
grok goal "Run halo-build: pick first story from STATE.md, implement with TDD, run tests, deploy preview."

# After it completes, check:
ls .halo/evidence/              # Evidence certificates
cat .halo/scores/S001.json      # First score
```

## Step 4: Run the Full Loop

```bash
# Autonomous loop (will run up to 50 cycles or until backlog empty):
bash grok-halo-runner.sh

# For a quick test (3 cycles max):
bash grok-halo-runner.sh 3
```

## Step 5: Verify Results

```bash
# Benchmark the repo:
bash grok-tests/benchmark.sh .

# Check pass^k reliability:
bash halo-passk.sh --scenarios halo-scenarios/ --k 5

# View regression dashboard:
python3 halo-regression-dashboard.py \
  --bench-dir .halo/scores \
  --passk-dir .halo/passk \
  --dash-dir .halo/dashboard \
  --report .halo/dashboard/regression-report.md \
  --baseline-file .halo/dashboard/regression-baseline.json \
  --mode full
```

## What Should Happen

```
Cycle 1: Pick story → Plan → TDD → Test → Verify → Deploy preview → Critique
              │
              ▼
         Evidence: GREEN_TEST ✅, FILE_DIFF ✅, DEPLOY_OK ✅
              │
              ▼
         Score: 5.8/6.0 → warm_start_directive: "improve error recovery"
              │
              ▼
Cycle 2: picks up warm-start → better error handling → better score
```

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `grok: command not found` | Install Grok Build: `curl -fsSL https://x.ai/cli/install.sh | bash` |
| Runner stuck on PAUSED | Set `STATUS: ACTIVE` in STATE.md |
| Verifier subagent fails | Check `grok spawn` works: `grok spawn 1 "echo hello"` |
| No evidence collected | Ensure build skill writes to `.halo/evidence/` |
| Benchmark below 80 | Run `bash grok-tests/benchmark.sh .` and fix lowest dimensions |

## Success Signatures

- `grok-halo-runner.sh` completes without errors
- `.halo/evidence/` has GREEN_TEST + DEPLOY_OK files
- `.halo/scores/` has score file per cycle
- Benchmark score ≥ 90/100
- Stories are being marked `done` in STATE.md
