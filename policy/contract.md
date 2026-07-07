# The subagent contract

Every delegation in airloom is two JSON documents: a **brief** going down, a **return** coming back. Both are small on purpose. The formats are harness-agnostic — they work whether the worker is an Ollama model called through `bridge/ollama-task.sh`, a hosted Sonnet subagent in Claude Code, or a worker mode in a VS Code extension. If you can't fill in the brief, you haven't finished thinking; if the worker can't fill in the return, the work didn't happen.

## The brief (orchestrator → worker)

```json
{
  "task_id": "short-slug",
  "objective": "One sentence. What exists after this task that didn't before.",
  "context": [
    "Curated excerpts ONLY — the exact code/config the task touches,",
    "the conventions that apply, the error being fixed. Not 'the repo'.",
    "Budget: aim under ~2K tokens for a 7B worker. Less is better."
  ],
  "acceptance_criteria": [
    "Checkable statements. 'dotnet build exits 0' not 'code is good'.",
    "Each one maps to a gate in gates/ or a check the orchestrator will run."
  ],
  "constraints": [
    "What the worker must NOT do: no new dependencies, don't touch file X,",
    "output a diff not a rewrite, etc."
  ],
  "output_format": "diff | file | json | prose-explanation",
  "escalation": "What to do when stuck: 'return BLOCKED with what you saw. Do not improvise.'"
}
```

**Rules for the orchestrator writing briefs** (see `policy/rigor.md` §6):

1. **One leaf task per brief.** If the objective contains "and then", split it.
2. **Context is a diet, not a dump.** Curate exact excerpts. A 7B given 900 relevant tokens beats a 7B given 20K loosely-relevant ones.
3. **Acceptance criteria are the contract.** If you can't write checkable criteria, the task is not delegatable — do it yourself.
4. **Name the escape hatch.** Workers must know that `BLOCKED` is a good answer and improvisation is not.

## The return (worker → orchestrator)

```json
{
  "task_id": "short-slug",
  "status": "DONE | BLOCKED | FAILED",
  "output": "The artifact itself (diff/file/json/prose per output_format).",
  "self_check": "What the worker did to convince itself (may be weak — gates are the real check).",
  "assumptions": ["Everything assumed but not verified. Empty on nontrivial work = bounce."],
  "not_verified": ["What the worker knows it did NOT check."],
  "not_done": ["Any part of the brief not attempted or truncated."],
  "blocked_reason": "Required iff status != DONE: what was hit, verbatim errors included."
}
```

**Validation happens in two layers.**

*Mechanical (the bridge, for local workers — zero orchestrator tokens spent):*

- Parses as JSON → else the raw text is preserved and the envelope records `conformance: "wrapped"`.
- `status` present and legal, and `DONE` carries a non-empty `output` → else `conformance: "violated"`.

*Judgment (the orchestrator, on reading the envelope):*

- `conformance: "violated"` → treat as `FAILED`; bounce with the specific violation.
- `conformance: "wrapped"` → the worker didn't self-report; judge the raw artifact directly, and track which models keep needing wrapping — they're candidates for rostering out.
- Nontrivial task with empty `assumptions` AND empty `not_verified` → bounce ("you didn't have no assumptions; you failed to notice them"). This is a judgment call — mechanical checks can't know which tasks are nontrivial.

## The verdict (orchestrator, after gating)

The orchestrator records one verdict per attempt — this is the journal line that makes the loop auditable and resumable:

```
[task_id] attempt N: ACCEPT | BOUNCE(reason, specific-corrections) | ESCALATE(next-rung) | ABANDON(why)
  gates: csharp=PASS docker=SKIP(no docker) json=PASS
  worker: coder@q4 (local)  tokens≈1.2k  wall=41s
```

Bounces must carry **specific corrections fed from gate output** — "CS0246 at Service.cs:41: type 'IWidget' not found; you invented an interface, use the existing IWidgetProvider from the context excerpt" — never "try again" or "improve the code". A bounce without new information is a wasted rung on the ladder (`policy/rigor.md` §8).
