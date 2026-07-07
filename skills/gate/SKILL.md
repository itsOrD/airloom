---
name: gate
description: >
  Convert an airloom worker's claims into evidence: run the deterministic gates
  (build, test, lint, schema, dry-run) against a delegated artifact, interpret
  PASS/FAIL/SKIP honestly, and feed failures verbatim into bounce briefs. Use
  inside the airloom loop after a worker returns and before accepting its work —
  "gate this", "verify the worker's output" — and whenever tempted to accept
  airloom-delegated work because it "looks right". Not for reviewing your own
  ordinary edits (that's the `verify` skill's job).
license: MIT
metadata:
  invocation: model-invoked after any delegation; user-invoked to check an artifact
---

# gate — evidence, not claims

Workers optimize for appearing done. The gate converts appearance into evidence
(`policy/rigor.md` §1). Nothing is accepted on a worker's word — or on yours,
when you authored it. (Paths here are relative to the airloom checkout —
`$AIRLOOM_ROOT` if set, else the plugin root.)

## Order of operations

1. **Envelope validity** (local workers: `bridge/ollama-task.sh` already did
   this): parses, legal status, DONE has an artifact. Malformed = bounce, zero
   judgment tokens spent.
2. **Deterministic gates** — `gates/gate.sh <kind> <target>` with kinds
   `csharp` (dotnet build; tests only with `AIRLOOM_GATE_TEST=1` — if a brief's
   criteria name tests, set it or the criterion silently goes ungated) ·
   `docker` (hadolint + build) · `k8s`
   (kubeconform → cluster dry-run → syntax parse) · `json` (well-formedness +
   required paths) · `auto` (route by filename). Each returns
   `{gate, status: PASS|FAIL|SKIP, detail}`. No gates in this repo for your
   stack? Any validator counts: compilers, linters, schema checkers, `--dry-run`
   flags, the test suite. Run the strictest one that exists.
3. **Judgment against the brief** — criteria one by one; each is met with
   evidence or it is not met. Gates can all pass while the artifact still fails
   its brief (right syntax, wrong behavior).
4. **Independent review** for nontrivial artifacts: a refute-biased reader with
   fresh context (skeptic agent, or the local reviewer role) — never the author
   grading itself, in either direction.

## Reading the three statuses honestly

- **PASS** — this gate's dimension is evidence-clean. Not "the work is good":
  a compiling wrong answer compiles. Proceed to judgment.
- **FAIL** — the artifact is defective in a machine-verified way. The `detail`
  field is your bounce material: quote it VERBATIM in the correction brief —
  "CS0246 at Service.cs:41: 'IWidget' not found" retrains the worker;
  "the build failed, fix it" teaches nothing. Never paraphrase a compiler.
- **SKIP** — the gate could not run (tool missing, no cluster). **A skipped
  gate is an unverified dimension, not a passed one.** Either verify that
  dimension yourself, another way, or carry "not verified: X" forward into your
  report. Silently promoting SKIP to PASS is how eval scorecards lie
  (`policy/rigor.md` §11).

## Bounce mechanics

Max 2 bounces per tier; the second requires a CHANGED failure shape — the same
compiler error twice means the tier can't see the problem, and attempt three
will be the same answer in a different font. Escalate instead
(`policy/orchestrator.md` ladder). Every verdict gets a journal line naming the
evidence you personally checked.

## Honest limits

- Gates verify form: syntax, types, schemas, "it builds", "tests pass". They do
  not verify meaning: threat models, performance under load, whether the tests
  test anything. Steps 3-4 exist because step 2 is not enough.
- A gate is only as good as its strictness — `k8s` degrades to a syntax parse
  without kubeconform, and says so in its detail. Read the detail, not just
  the status.
- Test-suite gates inherit the suite's blind spots: untested code gates green.
