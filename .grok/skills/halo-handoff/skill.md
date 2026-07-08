---
name: halo-handoff
description: Task escalation — packages context and hands off to Grok API, remote machine, or human.
allowed-tools: Read, Write, Shell, Grep
triggers: ["user", "model"]
---

# Halo Handoff — Task Escalation

Use when: local resources exhausted, need faster compute, task exceeds capacity, or human needs to decide.

## /goal Checklist

- [ ] Package context (STATE.md, current evidence, trajectory)
- [ ] Choose target: Grok API, remote machine, or human
- [ ] Execute handoff
- [ ] Monitor for completion

## Handoff Targets

### Grok API (Heavy Compute)
```bash
curl -X POST https://api.x.ai/v1/chat/completions \
  -H "Authorization: Bearer $XAI_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "grok-build-0.1",
    "messages": [{"role": "user", "content": "Continue Halo build cycle for story S<NNN>. Context: ..."}]
  }'
```

### Remote Machine (SSH/Tailscale)
```bash
rsync -avz .halo/ user@remote:/path/to/project/.halo/
ssh user@remote "cd /path/to/project && bash grok-halo-runner.sh"
```

### Human Report
Generate a formatted report to `HALO.md` escalation section: story ID, what's stuck, attempted fixes, suggested decision.
