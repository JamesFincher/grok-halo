---
name: halo-handoff
description: Task escalation & context packaging. Hands off to Grok API (Heavy compute), remote machine (SSH/Tailscale), or human. Includes MCP interop for cross-system task routing.
allowed-tools: Read, Write, Shell, Grep
triggers: ["user", "model"]
model: grok-build
---

# Halo Handoff — Task Escalation & Context Packaging

**Use when**: local resources exhausted, need Grok Heavy compute, task exceeds local capacity, cross-machine coordination needed, or human decision required.

## /goal Checklist

- [ ] Package context: STATE.md snapshot, current evidence, trajectory, scores
- [ ] Choose target: Grok API, remote machine, human, or MCP broker
- [ ] Execute handoff with structured payload
- [ ] Register handoff on Grok Dashboard
- [ ] Monitor for completion / response
- [ ] Re-ingest result on return

---

## Step 1: Package Context

```bash
#!/bin/bash
HANDOFF_DIR=".halo/handoff"
HANDOFF_ID="handoff-$(date +%Y%m%d-%H%M%S)-$(uuidgen | head -c 8)"
mkdir -p "$HANDOFF_DIR/$HANDOFF_ID"

# Bundle everything the target needs
cp STATE.md "$HANDOFF_DIR/$HANDOFF_ID/"
cp HALO.md "$HANDOFF_DIR/$HANDOFF_ID/"
cp .halo/state.json "$HANDOFF_DIR/$HANDOFF_ID/"

# Current cycle evidence
cp -r .halo/evidence/ "$HANDOFF_DIR/$HANDOFF_ID/evidence/" 2>/dev/null

# Scores and trajectories
cp -r .halo/scores/ "$HANDOFF_DIR/$HANDOFF_ID/scores/" 2>/dev/null
cp .halo/trajectories/GT-S*.json "$HANDOFF_DIR/$HANDOFF_ID/" 2>/dev/null | head -3

# Context narrative (human-readable brief)
jq -n \
  --arg story "$(jq -r '.current_story' .halo/state.json)" \
  --arg cycle "$(jq -r '.current_cycle' .halo/state.json)" \
  --arg status "$(jq -r '.last_cycle_status' .halo/state.json)" \
  --arg reason "$REASON" \
  '{
    handoff_id: "'"$HANDOFF_ID"'",
    timestamp: "'"$(date -u +%Y-%m-%dT%H:%M:%SZ)"'",
    source: "'"$(hostname)"'",
    project: "'"$(jq -r '.project.name' .halo/state.json)"'",
    current_story: $story,
    current_cycle: $cycle,
    status: $status,
    reason: $reason,
    expected_response: "APPROVED|REJECTED|CONTINUE",
    payload_files: []
  }' > "$HANDOFF_DIR/$HANDOFF_ID/manifest.json"

echo "Handoff packaged: $HANDOFF_DIR/$HANDOFF_ID"
```

---

## Step 2: Route to Target

### Target A: Grok API (Heavy Compute)

```bash
grok api submit \
  --model grok-heavy \
  --context "$HANDOFF_DIR/$HANDOFF_ID" \
  --goal "Continue Halo build cycle for story $(jq -r '.current_story' .halo/state.json).
          Full context in $HANDOFF_DIR/$HANDOFF_ID/.
          Return verdict: APPROVED/NEEDS_REVISION/REJECTED with evidence." \
  --worktree ".halo/worktrees/handoff-${HANDOFF_ID}" \
  --timeout 3600 \
  --register-dashboard \
  > "$HANDOFF_DIR/$HANDOFF_ID/grok-response.json"
```

```bash
# Alternative: direct API call with structured payload
curl -X POST https://api.x.ai/v1/grok/goal \
  -H "Authorization: Bearer $XAI_API_KEY" \
  -H "Content-Type: application/json" \
  -d "$(jq -n \
    --arg model "grok-heavy" \
    --arg goal "Continue Halo build cycle for story $(jq -r '.current_story' .halo/state.json)" \
    --arg context "$(cat $HANDOFF_DIR/$HANDOFF_ID/manifest.json)" \
    '{
      model: $model,
      goal: $goal,
      context: $context,
      worktree: ".halo/worktrees/handoff-'"$HANDOFF_ID"'",
      timeout_s: 3600,
      skills: ["halo-build"]
    }')"
```

### Target B: Remote Machine (SSH via Tailscale)

```bash
# Sync context to remote machine
rsync -avz \
  "$HANDOFF_DIR/$HANDOFF_ID/" \
  "user@remote-machine.tailnet:/path/to/project/.halo/handoff/$HANDOFF_ID/"

# Execute on remote
ssh user@remote-machine.tailnet \
  "cd /path/to/project && \
   grok goal \
     --model grok-heavy \
     --context .halo/handoff/$HANDOFF_ID/ \
     --worktree .halo/worktrees/handoff-${HANDOFF_ID} \
     'Continue Halo build cycle. Full context in .halo/handoff/$HANDOFF_ID/'"

# Pull results back
rsync -avz \
  "user@remote-machine.tailnet:/path/to/project/.halo/handoff/$HANDOFF_ID/" \
  "$HANDOFF_DIR/$HANDOFF_ID-results/"
```

### Target C: Human Escalation

```bash
HUMAN_REPORT="$HANDOFF_DIR/$HANDOFF_ID/human-report.md"

cat > "$HUMAN_REPORT" << 'HEREDOC'
# Halo Handoff — Human Decision Required

**Handoff ID**: $HANDOFF_ID
**Project**: $(jq -r '.project.name' .halo/state.json)
**Story**: $(jq -r '.current_story' .halo/state.json)
**Cycle**: $(jq -r '.current_cycle' .halo/state.json)
**Reason**: $REASON

## What Happened

$(cat .halo/evidence/verdict-S*.json | jq -r '.review_findings')

## Attempted Fixes

$(grep "attempt" .halo/run-log.jsonl | tail -3)

## Decision Needed

Please review and choose:
1. **APPROVE** — proceed with current implementation
2. **REVISE** — specific changes needed (describe below)
3. **ABANDON** — skip this story, move to next

## Your Decision

- [ ] APPROVE
- [ ] REVISE: ___
- [ ] ABANDON

---
Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ) by Grok-Halo Handoff Engine
HEREDOC

echo "Human report ready: $HUMAN_REPORT"
```

### Target D: MCP Broker (Cross-System Routing)

```bash
# MCP tool call for cross-system task routing
grok mcp invoke \
  --server "halo-handoff" \
  --tool "route-task" \
  --args "$(jq -n \
    --arg target "$MCP_TARGET" \
    --argjson payload "$(cat $HANDOFF_DIR/$HANDOFF_ID/manifest.json)" \
    '{
      target_agent: $target,
      skill: "halo-build",
      payload: $payload,
      timeout_s: 3600,
      require_ack: true
    }')"
```

---

## Step 3: Register on Dashboard

```bash
grok dashboard register-handoff \
  --id "$HANDOFF_ID" \
  --target "$TARGET_TYPE" \
  --story "$(jq -r '.current_story' .halo/state.json)" \
  --reason "$REASON" \
  --status "SUBMITTED"
```

---

## Step 4: Monitor & Re-Ingest

```bash
# Poll for completion
grok api status \
  --handoff "$HANDOFF_ID" \
  --timeout 3600 \
  > "$HANDOFF_DIR/$HANDOFF_ID/status.json"

# On completion: re-ingest results
RESULT=$(jq -r '.status' "$HANDOFF_DIR/$HANDOFF_ID/status.json")

case "$RESULT" in
  COMPLETED)
    # Merge results back into local state
    cat "$HANDOFF_DIR/$HANDOFF_ID/evidence/"* >> .halo/evidence/
    cat "$HANDOFF_DIR/$HANDOFF_ID/scores/"* >> .halo/scores/
    # Update STATE.md with remote cycle
    echo "Remote cycle completed: $HANDOFF_ID" >> .halo/run-log.jsonl
    ;;
  FAILED)
    echo "Handoff $HANDOFF_ID failed — escalating to human"
    grok dashboard escalate --handoff "$HANDOFF_ID"
    ;;
  TIMEOUT)
    echo "Handoff $HANDOFF_ID timed out — retry or escalate"
    ;;
esac
```

---

## Handoff Decision Matrix

| Trigger | Target | Reasoning |
|---------|--------|-----------|
| Local context window exhausted | Grok API | Fresh context, full model capability |
| Need parallel subagents > 2 | Grok Heavy API | Heavy supports 8–16 parallel spawns |
| Task requires GPU/special hardware | Remote machine | Offload to appropriate hardware |
| 3 failed attempts on same story | Human | Human judgment needed on approach |
| Budget PAUSE signal | Human | Financial decision — continue or stop? |
| Cross-project dependency | MCP broker | Other agent/team needs to complete first |
| Nightly consolidation run | Grok API (batch) | Async, no real-time requirement |

---

## Integration

Called by halo-build when:
- Attempt > 3 on same story → escalate to human
- Verdict REJECTED → escalate to human
- Context window nearing limit → handoff to Grok API
- Resource exhaustion → handoff to remote machine

```bash
grok spawn 1 \
  --skill halo-handoff \
  "Handoff cycle S<NNN>. Reason: 3 failed attempts. Target: human."
```
