---
name: brief
description: >
  Write an airloom contract brief for delegating one leaf task to a cheaper
  worker (local Ollama model or hosted cheap tier): one objective, curated
  context on a strict diet, checkable acceptance criteria, constraints, and the
  BLOCKED escape hatch. Use when running the airloom loop (the `conduct` skill)
  and about to hand work down — "write a brief for this worker", "prep this for
  the local model" — or when airloom-delegated work keeps coming back wrong,
  which is usually a brief defect. Not for ordinary chat or non-airloom subagent
  use.
license: MIT
metadata:
  invocation: model-invoked when delegating; user-invoked to draft or repair a brief
---

# brief — the one-page contract

A worker's output quality is mostly determined before it starts: by the brief.
Format lives in `policy/contract.md`; this skill is how to fill it well.

## The six fields, and the test each must pass

**objective** — one sentence: what exists after this task that didn't before.
Test: contains no "and then". If it does, split the task.

**context** — curated excerpts ONLY: the exact code being touched, the
conventions that apply, the error being fixed. Test: every line earns its place.
A small model given 900 relevant tokens beats the same model given 20K
loosely-relevant ones — irrelevant context isn't neutral, it actively degrades
output (`policy/rigor.md` §6). Aim under ~2K tokens for a 7-8B worker. Never
paste "the repo".

**acceptance_criteria** — checkable statements. Test: for each criterion, name
the command or observation that decides it. "dotnet build exits 0" ✓ ·
"kubeconform accepts it" ✓ · "handles the null case (test X passes)" ✓ ·
"code is clean" ✗ — not checkable, delete or replace. **If you cannot write
checkable criteria, the task is not delegatable — do it yourself.** That rule
is the single biggest quality lever in this system.

**constraints** — the blast radius: what must NOT change, no new dependencies.
Small models expand scope unless fenced.

**output_format** — its own field, not a constraint: `diff | file | json |
prose-explanation`. Test: the gate you plan to run can consume it.

**escalation** — always the same sentence, always present: *"If anything is
ambiguous, contradictory, or requires information not in this brief: return
status BLOCKED with what you saw. Do not guess. Do not improvise."* Workers must
know BLOCKED is a good answer, or they bury surprises (`policy/rigor.md` §12).

## Worked example

```json
{
  "task_id": "orders-404",
  "objective": "GET /orders/{id} returns 404 ProblemDetails for unknown ids instead of 500.",
  "context": [
    "OrdersController.Get (excerpt): ...12 lines...",
    "OrderStore.Find returns null when not found (signature + doc comment).",
    "House style: ProblemDetails via Results.Problem(); file-scoped namespaces."
  ],
  "acceptance_criteria": [
    "dotnet build exits 0",
    "existing tests still pass (dotnet test)",
    "new/changed code returns NotFound with ProblemDetails when Find yields null"
  ],
  "constraints": ["touch only OrdersController.cs", "no new packages", "output: complete updated file"],
  "output_format": "file",
  "escalation": "If anything is ambiguous or contradicts what you see, return status BLOCKED with what you saw. Do not guess."
}
```

## When work bounces, suspect the brief first

Before burning a retry, re-read the brief through the failure: was the criterion
actually checkable? Was the needed context present, or did the worker invent an
interface because you never showed it the real one? A bounce with corrections
costs a rung on the ladder; a repaired brief resets the odds. And when the same
task class keeps failing on good briefs — the tier is out of its depth; reroute
(`policy/orchestrator.md` routing table).

## Honest limits

- A perfect brief cannot buy taste, architecture, or security judgment — those
  stay with the strongest model regardless (`policy/rigor.md`).
- The under-2K-token context guidance is for small local workers; hosted cheap
  tiers tolerate more, but the discipline still pays.
- Briefs assume the requirement is already resolved. Writing a brief IS the
  test: if you can't, the thinking isn't done — no worker fixes that.
