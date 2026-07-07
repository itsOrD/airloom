# airloom

![license](https://img.shields.io/badge/license-MIT-blue)
![platform](https://img.shields.io/badge/platform-Apple%20Silicon%20·%2024%20GB-111)
![harness](https://img.shields.io/badge/Claude%20Code-plugin%20%2B%20portable%20skills-6f42c1)
![stack](https://img.shields.io/badge/stack-C%23%20·%20GCP%20·%20Docker%20·%20k8s-2f8a87)

> **One strong model conducts. Small local models do the typing. Deterministic
> gates keep everyone honest.**

airloom runs frontier-grade agent work on a **single 24 GB fanless MacBook Air**
that must also keep Teams, Outlook, and a browser alive. A cloud frontier model
(Claude Opus via GitHub Copilot Enterprise, or Claude Code) is the
**orchestrator and quality gate**; local models served by [Ollama](https://ollama.com)
are the **workers**; compilers, tests, and schema validators are the
**evidence**. The only remote call in the whole system is the orchestrator's API.

The name: the MacBook **Air**; a **loom** weaving parallel worker threads; and an
*heirloom* — a frontier model's working discipline, handed down to models too
small to hold it themselves.

---

## The idea in one paragraph

What makes a frontier agent good decomposes into **capability** (can't transfer)
and **discipline** (can). You cannot prompt a 7B into having a disposition — but
you can build a loop whose *structure* produces the same observable behavior:
contract briefs with checkable acceptance criteria in, deterministic gate
evidence out, refute-biased independent review, a hard escalation ladder,
explicit terminal states, honest coverage accounting. **Rigor is a property of
the loop, not the model.** The full self-analysis — written by a frontier model
about its own behavior — is [`policy/rigor.md`](policy/rigor.md), and it is the
design rationale for every file here.

## Architecture — one machine, one remote call

```mermaid
flowchart TB
    CLOUD(["☁️  frontier model API — Opus<br/>the ONLY remote call"])
    subgraph machine["🖥️  one machine · 24 GB fanless M5 Air"]
      direction TB
      HH["host harness<br/>VS Code Copilot / Claude Code<br/><b>= the orchestrator seat</b>"]
      B["bridge · ollama-task.sh<br/>RAM preflight → dispatch → envelope"]
      OL["Ollama server<br/>one model resident · 2 slots<br/>airloom-fast / -coder / -reviewer / -heavy"]
      GT["gates · deterministic evidence<br/>dotnet · hadolint · kubeconform · jq<br/>PASS / FAIL / SKIP"]
    end
    HH <-->|orchestrator session| CLOUD
    HH -->|contract brief| B
    B <-->|/api/chat| OL
    B -->|artifact| GT
    GT -->|evidence| HH
```

## The loop that buys quality back

A 7-8B model overclaims — it reports success whether or not it succeeded. You
don't fix that with prompts; you fix it with a loop where un-rigorous work
**cannot exit**. Briefs go down, gate evidence comes back, the strong model holds
the verdict, and a hard ladder stops anything from doom-looping:

```mermaid
sequenceDiagram
    autonumber
    participant O as Orchestrator (Opus)
    participant W as Local worker
    participant G as Gate (deterministic)
    O->>O: decompose → one leaf task + checkable criteria
    O->>W: contract brief (curated context, BLOCKED-is-ok)
    W-->>O: artifact + self-report
    O->>G: run the gate on the artifact
    G-->>O: FAIL — «kubeconform: httpGet.port required»
    O->>W: BOUNCE — the validator's words, verbatim
    W-->>O: artifact v2
    O->>G: run the gate
    G-->>O: FAIL — same shape
    O->>O: ESCALATE — 2 strikes ⇒ heavier tier
    Note over O,G: …until PASS, then ACCEPT with evidence — never on a claim
```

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

Full walkthrough in **[QUICKSTART.md](QUICKSTART.md)** (fresh clone → first gated
task in about ten minutes). The short version:

```sh
brew install jq                               # everything here speaks JSON through jq
ollama/install.sh && ollama/install.sh env    # local roster + server tuning (Ollama ≥ 0.31.1)
eval/run-eval.sh                              # baseline scorecard for YOUR stack
open docs/teach/index.html                    # learn the physics interactively
```

Then pick your profile — same policies, contract, gates, and roster in both;
only the orchestrator's seat differs:

| | Orchestrator | How workers are reached | Setup |
|---|---|---|---|
| **Work** | Copilot Enterprise Opus (1M), in VS Code, **no GitHub CLI** | native custom agents + parallel subagents + **BYOK**-Ollama | [`docs/profile-work.md`](docs/profile-work.md) |
| **Personal** | Claude Code Opus 4.8 (1M) | the airloom plugin (`/plugin install`) + hosted Sonnet/Haiku | [`docs/profile-personal.md`](docs/profile-personal.md) |

> **BYOK** ("bring your own key") is the VS Code Copilot feature that lets you
> add outside model providers — including a local Ollama server — to the model
> picker. On an Enterprise seat it's admin-gated but on by default, and local
> usage burns zero Copilot credits. It's what lets Opus orchestrate while local
> models do the work, without a second subscription.

Install the whole thing as a Claude Code plugin:

```
/plugin marketplace add <you>/airloom
/plugin install airloom@airloom
```

## What this is not

- **Not a distributed system** — one machine, by design. The only network hop is
  the orchestrator's model API.
- **Not a claim that local 7-9Bs match frontier models.** They don't; the loop
  exists precisely because they don't. Architecture, security, ambiguity, and
  taste never leave the orchestrator ([`policy/rigor.md`](policy/rigor.md),
  "what does not transfer").
- **Not a sandbox.** Gates run the real toolchain, so they *execute* the code
  they judge — read [SECURITY.md](SECURITY.md) before pointing them at
  untrusted contributions.
- **Not a marathon-autonomy harness** — for hours-long budgeted runs with resume
  manifests, pair `conduct` with a durable-orchestration skill; this repo is the
  per-task quality loop and the machine-specific physics.
- **Not universal.** It is deliberately ultra-specific: 24 GB fanless Apple
  Silicon, a C#/GCP/Docker/Kubernetes stack, Copilot-Enterprise/Claude-Code
  entitlements, the mid-2026 model landscape. Fork and re-verify for yours —
  [`docs/model-roster.md`](docs/model-roster.md) documents the upgrade protocol.

## Provenance & honesty

Built mid-2026. Model facts (sizes, KV constants, benchmark scores, policy
defaults, issue references) were researched with adversarial verification and
carry citations in [`docs/model-roster.md`](docs/model-roster.md); the
interactive guide has an honesty ledger distinguishing verified numbers from
estimates. Where something is a bet rather than a fact (e.g., choosing
text-brief workers over tool-calling workers to bank C# quality), the docs say
so and say why. Scripts target macOS's stock bash 3.2 and are tested on it; the
repo has been through a quality review and a security review whose findings live
in the git history.

MIT — see [LICENSE](LICENSE). Security posture and threat model: [SECURITY.md](SECURITY.md).
