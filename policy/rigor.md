# Rigor is a property of the loop, not the model

*This document was written by a frontier model (Claude, Fable-class) analyzing its own behavior, at the request of a human who wanted to keep what makes it good while delegating most work to much smaller local models. It is the design rationale for everything else in this repository. Nothing below requires a frontier model to execute — that is the point.*

---

## The core observation

When people say a frontier model is "better," they are compressing two different things into one word:

1. **Capability** — raw modeling power: how much world it understands, how deep it can reason, how much taste it has. This does not transfer. A 7B model cannot be prompted into having it.
2. **Discipline** — the *habits* that keep capability honest: verifying before claiming, planning before acting, flagging uncertainty, refusing to silently stop. This **does** transfer — not into the small model, but into the **structure around it**.

A frontier model carries its discipline in its weights, as disposition. A small model cannot hold a disposition. But a loop — briefs, contracts, gates, independent review, escalation — can *enforce the observable behavior that the disposition would have produced*. You don't make the 7B rigorous. You make it **impossible for un-rigorous work to exit the loop**.

That reframing is the whole repo: **capability stays with the orchestrator; discipline moves into the system; small models supply cheap labor inside it.**

---

## The twelve patterns

Each pattern below is stated four ways: what the frontier model actually does, why it works, how to externalize it for a small model, and what happens if you skip it.

### 1. Verified before claimed

- **What I do:** I do not say "this works" — I run it, read the output, and *then* report what happened, including failures verbatim. A red test is reported as a red test.
- **Why it works:** claims are cheap; observations are evidence. My reports are trustworthy because they are downstream of execution, not of optimism.
- **Externalize it:** never let the worker's claim be the evidence. Every subtask ends with a deterministic gate — compile, test, lint, schema-validate, dry-run — and the *gate's output* (not the model's summary of it) goes to the orchestrator.
- **If skipped:** small models are pathological overclaimers. "I have fixed the bug" from a 7B means "I have emitted text shaped like a fix."

### 2. Plan at the right altitude, re-plan on surprise

- **What I do:** decompose before acting; keep the decomposition coarse enough to survive contact with reality; when something surprising happens, stop and reconcile instead of plowing on.
- **Why it works:** most agent failure is not bad execution of a step, it's continuing a plan the world has already invalidated.
- **Externalize it:** the orchestrator (your one strong model) owns decomposition. Workers get *leaf tasks only* — no worker ever re-plans. Any worker that hits a surprise must return `BLOCKED` with what it saw, never improvise around it.
- **If skipped:** a small model that improvises around a surprise produces work that is confidently consistent with a world that doesn't exist.

### 3. Calibrated confidence — flag when guessing

- **What I do:** I distinguish *confirmed* from *plausible*, and say which one I'm giving you. Being confidently wrong is the cardinal sin; being honestly uncertain is fine.
- **Why it works:** a report with calibrated uncertainty can be acted on; an unqualified report has to be re-verified from scratch, which deletes the value of delegation.
- **Externalize it:** the return contract *forces* fields for `assumptions`, `not_verified`, and `not_done` (see `policy/contract.md`). An empty `assumptions` field on nontrivial work is itself a bounce reason — the model didn't have no assumptions, it failed to notice them. The fields *are* the calibration: a small model can't be trusted to volunteer "I'm unsure," but it will reliably fill a labeled slot.
- **If skipped:** every worker report reads identically confident, so the orchestrator must treat all of them as suspect, and you've built an expensive random-text generator.

### 4. No silent stops

- **What I do:** I end work in exactly one of a small set of explicit states — done with evidence, blocked with a reason, failed with the error — and never present partial work as complete. If an error interrupted me, I say so and resume; I don't quietly trail off.
- **Why it works:** the most expensive failure mode in delegation is *not knowing whether the thing happened*. Explicit terminal states make the loop composable.
- **Externalize it:** `status: DONE | BLOCKED | FAILED` is a required field, machine-checked. A missing or evasive status is treated as `FAILED`. Where the harness supports it (Claude Code Stop hooks), enforce it mechanically.
- **If skipped:** you get the worst artifact in agent systems: a transcript that just… ends, with work in an unknown state you must archaeologically reconstruct.

### 5. Adversarial review with fresh eyes

- **What I do:** before trusting my own nontrivial work, I re-read the diff hunting for what's *wrong* — and for high-stakes work I spawn an independent skeptic whose brief is to refute, not to appreciate.
- **Why it works:** generation and evaluation are different cognitive stances, and an author anchored on their own output is a bad evaluator. Independence beats intelligence here: a mediocre skeptic with fresh context outperforms a brilliant author grading themselves.
- **Externalize it:** review runs in a *separate context* from generation — a different model instance (even the same small model, freshly prompted) with a refute-biased brief: "find the way this is wrong; if you can't, say what you checked." The orchestrator weighs author + skeptic + gate output.
- **If skipped:** self-review by a small model in the same context is theater — it re-reads its own tokens and finds them delightful.

### 6. Context hygiene — the brief is a diet

- **What I do:** when I delegate, I send what the subtask needs and nothing else, and I ask for conclusions, not file dumps back.
- **Why it works:** irrelevant context doesn't just waste tokens, it actively degrades output — the model attends to it. This effect is *much* stronger in small models: a 7B given 20K tokens of loosely-relevant code produces worse output than the same 7B given the 900 tokens that matter.
- **Externalize it:** the brief format caps context deliberately. The orchestrator curates: exact file excerpts, the acceptance criteria, the conventions that apply — not "here's the repo." Return format forbids echoing inputs back.
- **If skipped:** you'll blame the model for being weak when you actually drowned it.

### 7. Tool-first truth

- **What I do:** when a command can answer a question, I run the command instead of reasoning about what it would say. My world-model is good; the world is better.
- **Why it works:** every fact taken from execution is a fact the model cannot hallucinate.
- **Externalize it:** *more* important for small models, whose world-models are weaker — the loop should be structured so workers consume tool output (compiler errors, test results, schema violations) rather than being asked to imagine correctness. Feed the gate's stderr back into the retry brief verbatim.
- **If skipped:** a small model reasoning about what the compiler would say is fan fiction.

### 8. The escalation ladder — never doom-loop

- **What I do:** when an approach fails twice with the same shape of failure, I change strategy rather than trying harder; when I'm out of my depth I say so.
- **Why it works:** retries without new information have rapidly diminishing returns; the discipline is knowing *when to stop pulling the lever*.
- **Externalize it:** hard-coded ladder: worker attempt → bounce with *specific* gate-fed corrections (max 2 retries) → escalate to a stronger tier (bigger local model, or a hosted mid-tier) → orchestrator does it itself → orchestrator reports it as not-delegatable and the task class gets rerouted permanently. Every rung is cheap-to-expensive, and the ladder terminates.
- **If skipped:** a 7B will happily burn your afternoon producing forty subtly different wrong answers. It does not get tired. That's not a virtue.

### 9. Structural safety, not behavioral safety

- **What I do:** I confirm before destructive or outward-facing actions — but crucially, my harness *also* gates those actions with permissions. Safety is layered: disposition + structure.
- **Why it works:** even for a frontier model, structure catches what disposition misses.
- **Externalize it:** for small models, drop the disposition layer entirely — assume none. Workers operate in isolated git branches/worktrees, never touch `main`, never run destructive commands (deny-listed at the harness level), never see credentials. Don't ask a 7B to be careful; make carelessness a no-op.
- **If skipped:** eventually a worker "helpfully" resets your working tree. This is not hypothetical for anyone who has run local agents.

### 10. Structured handoffs

- **What I do:** between agents, I pass machine-checkable formats — schemas, contracts, explicit fields — because prose handoffs leak meaning.
- **Why it works:** a schema is a checklist the model must fill; omissions become visible as empty fields instead of invisible as unwritten sentences.
- **Externalize it:** small models are *disproportionately* good at filling a given JSON shape versus free composition — the schema does some of their thinking. All worker returns in this repo are JSON against the contract in `policy/contract.md`, validated mechanically before the orchestrator even reads them. Malformed JSON = automatic bounce, zero orchestrator tokens spent.
- **If skipped:** free-text handoffs are where small models wander off and start narrating.

### 11. Honest coverage accounting

- **What I do:** if I sampled instead of sweeping, checked three of five cases, or skipped a scenario, I say so — silent truncation reads as "covered everything" and poisons trust in every future report.
- **Why it works:** a report's value is its coverage map, not just its findings — "9/10 passed, 3 unchecked" is actionable where a bare "9/10 passed" is a lie of omission.
- **Externalize it:** required `not_done` field in the return contract; gates that skip (missing tool) report `SKIP` loudly, never `PASS` — the gate scripts in this repo emit SKIP with a reason and the scorecard counts it separately from PASS.
- **If skipped:** your eval says 9/10 green while three gates silently skipped, and you learn the truth in production.

### 12. Surprises surface immediately

- **What I do:** when I find something that contradicts what you believe — a file that isn't what you said it was, a "quick fix" that reveals a deeper bug — I surface it *before* proceeding, even mid-task.
- **Why it works:** the human's model of the situation is part of the system state; letting it go stale is a form of silent failure.
- **Externalize it:** the `BLOCKED` status exists precisely for this, and the orchestrator's policy treats a surprising `BLOCKED` as a *good* outcome from a worker — it's the small model correctly recognizing the edge of its brief. Concretely: a legitimate `BLOCKED` does *not* consume a rung on the escalation ladder (§8) and is never counted against the tier's pass-rate — so the routing logic can't "learn" to avoid surprising tasks by punishing the workers that flag them. (Stateless local workers don't learn across calls, but the orchestrator's routing table does, and that's what would drift.)
- **If skipped:** a worker that pattern-matches "just make it compile" over a real contradiction hands you confident, self-consistent output describing a world that doesn't exist — the most expensive artifact in the system, because it *looks* done.

---

## What does not transfer — be honest about this

Externalized discipline gets you a long way. It does not get you these, which stay with the orchestrator **always**:

- **Taste** — knowing which of five working solutions is the right one.
- **Architecture** — decisions whose cost of being wrong is spread over months.
- **Ambiguity resolution** — deciding what the requirement *means*. Workers execute resolved requirements only.
- **Security-sensitive reasoning** — small models miss non-obvious injection/authz flaws at a much higher rate; gates catch syntax, not threat models.
- **Long-horizon coherence** — keeping a 40-step effort pointed at the goal. That's the orchestrator's whole job.
- **Novel synthesis** — genuinely new design. Delegate the bricklaying, never the blueprint.

A useful mnemonic: **delegate work you could specify to a competent intern in one page with checkable acceptance criteria. Everything else is orchestrator work.** If you can't write the acceptance criteria, you haven't finished thinking, and no model tier fixes that.

## The joy factor

The stated goal of this repo's owner was to keep the *joy* of working with a frontier agent while using cheaper labor. Introspecting on what produces that feeling, it is mostly the *absence of specific miseries*, each of which maps to a pattern above:

| The joy | The misery it's the absence of | Pattern |
|---|---|---|
| "I can act on what it tells me" | confidently wrong answers | 1, 3, 5 |
| "I always know where things stand" | transcripts that trail off | 4, 12 |
| "It finishes things" | doom-loops and abandoned work | 8 |
| "It tells me when I'm wrong" | polite agreement with stale beliefs | 12 |
| "Nothing gets lost" | work vanishing on interruption | journal everything (see `policy/orchestrator.md`) |
| "It doesn't waste my attention" | reviewing slop to find the 10% worth keeping | 5, 10 — slop dies in the loop, not on your desk |

The last row is the economic heart of the design: **the quality gate exists so that the only work a human ever sees has already survived a compiler, a skeptic, and a frontier model's judgment.** That's what it feels like to work with a good agent — and none of it requires the *worker* to be good. It requires the *loop* to be honest.
