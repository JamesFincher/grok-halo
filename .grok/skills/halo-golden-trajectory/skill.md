---
name: halo-golden-trajectory
description: Records step sequences of successful cycles. Detects drift in future cycles. Auditable path evidence.
allowed-tools: Read, Write
triggers: ["model"]
---

# Halo Golden Trajectory — Step Recording & Drift Detection

## /goal Checklist

- [ ] Record step sequence for current cycle
- [ ] Compare against last 3 golden trajectories
- [ ] If drift >30% → PAUSE and flag
- [ ] Archive to .halo/trajectories/archive/

## Trajectory Format

```json
{
  "cycle": 1,
  "timestamp": "2026-07-08T12:00:00Z",
  "story": "S1",
  "steps": [
    {"phase": "plan", "step": "economic_check", "duration_s": 2},
    {"phase": "plan", "step": "warm_start", "duration_s": 3},
    {"phase": "plan", "step": "pick_story", "duration_s": 1},
    {"phase": "execute", "step": "write_test", "duration_s": 45},
    {"phase": "execute", "step": "implement", "duration_s": 120},
    {"phase": "execute", "step": "test_pass", "duration_s": 15},
    {"phase": "verify", "step": "subagent_spawn", "duration_s": 5},
    {"phase": "verify", "step": "verdict_approved", "duration_s": 30},
    {"phase": "deploy", "step": "build", "duration_s": 60},
    {"phase": "deploy", "step": "preview_deploy", "duration_s": 45}
  ],
  "evidence": ["GREEN_TEST", "FILE_DIFF", "DEPLOY_OK"],
  "state_snapshot": {"files_changed": 4, "tests_added": 2, "deploy_url": "https://preview-xxx.vercel.app"}
}
```

## Drift Detection

Compare step sequence of current cycle against last 3 approved cycles. Drift score = edit distance between step sequences. If >30%, write to `.halo/trajectories/drift-log.json` and instruct runner to PAUSE.
