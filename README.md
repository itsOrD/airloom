# airloom

**One strong model conducts. Small local models do the typing. Deterministic
gates keep everyone honest.**

airloom is an orchestration toolkit for running frontier-grade agent work on a
**single 24 GB fanless MacBook Air** that must simultaneously keep Teams,
Outlook, and a browser alive. One cloud frontier model (Claude Opus via GitHub
Copilot Enterprise, or Claude Code) is the **orchestrator and quality gate**;
local models served by Ollama are the **workers**; compilers, tests, and schema
validators are the **evidence**. The only remote call in the whole system is
the orchestrator's API.

The name: the MacBook **Air**; a **loom** weaving parallel worker threads; and
an *heirloom* — a frontier model's working discipline, passed down to models
too small to hold it themselves.

## The idea in one paragraph

What makes a frontier agent good decomposes into **capability** (can't
transfer) and **discipline** (can). You cannot prompt a 7B into having a
disposition — but you can build a loop whose *structure* produces the same
observable behavior: contract briefs with checkable acceptance criteria in,
deterministic gate evidence out, refute-biased independent review, a hard
escalation ladder, explicit terminal states, honest coverage accounting.
**Rigor is a property of the loop, not the model.** The full self-analysis —
written by a frontier model about its own behavior — is
[`policy/rigor.md`](policy/rigor.md), and it is the design rationale for every
file here.

## Map

```
policy/       the constitution: rigor.md · orchestrator.md (routing/ladder) · contract.md
skills/       portable behaviors: conduct · brief · gate · mentor  (SKILL.md + INSTALL.md each)
bridge/       ollama-task.sh — the only path to local workers (RAM preflight, envelope, validation)
gates/        csharp · docker · k8s · json + dispatcher — PASS/FAIL/SKIP, skips loud
ollama/       models.conf (single source of truth) · serve.env · role templates · install.sh
agents/       Claude Code subagents: worker · skeptic · local-runner
hooks/        bash guard · JSON/YAML gate-on-write · opt-in strict stop guard
eval/         10 stack-representative tasks + scorecard — how "good enough?" becomes a number
docs/         architecture · profile-work · profile-personal · model-roster · talking-points
docs/teach/   interactive field guide (RAM/KV simulator, quantization, thermals, the loop)
```

## Quickstart

```sh
brew install jq                               # everything here speaks JSON through jq
ollama/install.sh && ollama/install.sh env    # local roster + server tuning (Ollama ≥ 0.31.1)
eval/run-eval.sh                              # baseline scorecard for YOUR stack
open docs/teach/index.html                    # learn the physics interactively
```

Then pick your profile — same policies, contract, gates, and roster in both;
only the orchestrator's seat differs:

- **Work** (VS Code + Copilot Enterprise, GitHub CLI blocked):
  [`docs/profile-work.md`](docs/profile-work.md) — native VS Code custom
  agents + parallel subagents + BYOK-Ollama, with the two day-one
  verifications that gate the whole plan.
- **Personal** (Claude Code): [`docs/profile-personal.md`](docs/profile-personal.md)
  — or install the whole thing as a plugin:
  `/plugin marketplace add <you>/airloom` → `/plugin install airloom@airloom`.

## What this is not

- Not a distributed system — one machine, by design.
- Not a claim that local 7-9Bs match frontier models. They don't; the loop
  exists precisely because they don't. Architecture, security, ambiguity, and
  taste never leave the orchestrator (`policy/rigor.md`, "what does not
  transfer").
- Not a marathon-autonomy harness — for hours-long budgeted runs with resume
  manifests, pair the `conduct` skill with a durable-orchestration skill; this
  repo is the per-task quality loop and the machine-specific physics.
- Not universal. It is deliberately ultra-specific: 24 GB fanless Apple
  Silicon, C#/GCP/Docker/Kubernetes stack, Copilot-Enterprise/Claude-Code
  entitlements, July 2026 model landscape. Fork and re-verify for yours —
  `docs/model-roster.md` documents the upgrade protocol.

## Provenance & honesty

Built July 2026. Model facts (sizes, KV constants, benchmark scores, policy
defaults, issue references) were researched with adversarial verification and
carry citations in `docs/model-roster.md`; the interactive guide has an honesty
ledger distinguishing verified numbers from estimates. Where something is a
bet rather than a fact (e.g., choosing text-brief workers over tool-calling
workers to bank C# quality), the docs say so and say why. Scripts target
macOS's stock bash 3.2 and are tested on it.

MIT — see [LICENSE](LICENSE).
