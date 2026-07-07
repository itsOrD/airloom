# Architecture

**One system, one machine.** Everything below runs on a single 24GB M5 MacBook
Air. The only remote call in the entire design is the API connection to the one
cloud frontier model that plays orchestrator. Workers are local processes;
gates are local processes; there is no multi-machine anything.

```
┌─────────────────────────── the one machine ────────────────────────────┐
│                                                                         │
│   ┌────────────────────┐        one remote call         ┌────────────┐  │
│   │  host harness      │ ◄──────────────────────────────►│ cloud API  │  │
│   │  (VS Code mode /   │      the ORCHESTRATOR:          │ (Opus via  │  │
│   │   Claude Code)     │      judgment, briefs, gate     │  Copilot / │  │
│   └───┬──────────┬─────┘      verdicts, synthesis        │  Claude)   │  │
│       │          │                                       └────────────┘  │
│       │ briefs   │ verdicts (accept/bounce/escalate)                     │
│       ▼          │                                                       │
│   ┌──────────────┴──┐   localhost:11434   ┌───────────────────────────┐  │
│   │ bridge/         │ ◄──────────────────► │ Ollama server             │  │
│   │ ollama-task.sh  │   /api/chat          │  ONE base model resident  │  │
│   │ (preflight, RAM │                      │  2 parallel slots (conf)  │  │
│   │  guard, envelope│                      │  airloom-fast/-coder/     │  │
│   │  validation)    │                      │  -reviewer/-heavy roles   │  │
│   └───────┬─────────┘                      └───────────────────────────┘  │
│           │ artifacts                                                     │
│           ▼                                                               │
│   ┌─────────────────┐                                                     │
│   │ gates/          │  dotnet build/test · hadolint/docker build ·        │
│   │ (deterministic  │  kubeconform/dry-run · jq schema checks             │
│   │  evidence)      │  → PASS / FAIL / SKIP, detail fed back verbatim     │
│   └─────────────────┘                                                     │
└─────────────────────────────────────────────────────────────────────────┘
```

## The role split (emulating a frontier agent with a mixed fleet)

The target behavior is what a frontier coding agent does natively: plan,
delegate, verify, report honestly, never trail off. Here that behavior is
**assembled** from parts (`policy/rigor.md` explains the mapping):

| Frontier-agent faculty | Who provides it here |
|---|---|
| Judgment, decomposition, taste, final synthesis | the one cloud model (orchestrator) |
| Typing: implementation, drafts, mechanical edits | local Ollama roles / hosted cheap tiers |
| Self-verification reflex | `gates/` — deterministic, model-free |
| Fresh-eyes self-review | skeptic dispatch (fresh context, refute-biased) |
| "No silent stops", status discipline | the contract's required `status` + hooks |
| Safety disposition | structural: guard hook, branch isolation, RAM preflight |

## Components

- **`policy/`** — the constitution. `rigor.md` (why), `orchestrator.md`
  (standing orders + routing + ladder), `contract.md` (brief/return/verdict
  formats). Everything else implements these.
- **`skills/`** — portable behaviors for whatever harness hosts the
  orchestrator: `conduct` (the loop), `brief`, `gate`, `mentor`. Vendor-neutral
  bodies, per-host `INSTALL.md`.
- **`bridge/ollama-task.sh`** — the ONLY path to local workers. Owns preflight
  (pressure normal, free % ≥ floor, server up), dispatch, metrics, and mechanical
  contract validation, so malformed work dies before it costs orchestrator
  tokens.
- **`gates/`** — evidence. One JSON verdict per run; SKIP is loud; FAIL detail
  is quoted verbatim into bounce briefs.
- **`ollama/`** — the roster (`models.conf`, single source of truth), server
  tuning (`serve.env`), role templates, installer.
- **`agents/` + `hooks/` + `.claude-plugin/`** — the Claude Code plugin layer
  (personal profile): worker/skeptic/local-runner subagents; guard,
  gate-on-write, and strict-stop hooks.
- **`eval/`** — 10 stack-representative tasks + scorecard; run it whenever the
  roster changes — it measures first-attempt gate pass-rate per task class;
  live bounce-rates accrue in the work journal. Together they drive the
  routing table.

## The two profiles (same system, different orchestrator seat)

| | **Work profile** | **Personal profile** |
|---|---|---|
| Orchestrator | Claude Opus (1M) via GitHub Copilot Enterprise | Claude Opus 4.8 (1M) via Claude Code |
| Host harness | VS Code (no GitHub CLI — admin-blocked) | Claude Code CLI |
| Cheap hosted tiers | (limited — that's the point; lean local) | Sonnet / Haiku subagents |
| Local tiers | Ollama roles via bridge | Ollama roles via bridge (same) |
| Skills delivery | chat modes / mode instructions (see `skills/*/INSTALL.md`) | airloom plugin |
| Setup doc | `docs/profile-work.md` | `docs/profile-personal.md` |

Policies, contract, gates, bridge, roster, eval: **identical** across profiles.
A brief written at work is a valid brief at home.

## Design decisions, with reasons

- **One roster file.** Model churn is constant; `ollama/models.conf` is the
  only file that names base models, so a roster upgrade is a one-line diff and
  an `install.sh` re-run.
- **Transport envelope ≠ worker contract.** The bridge's envelope reports what
  *happened* (transport, conformance, metrics) separately from what the worker
  *claims* (the contract JSON). A worker can lie inside a perfectly healthy
  envelope; keeping the layers separate keeps the lie findable.
- **Gates are model-free.** No LLM anywhere in `gates/` — a gate that asks a
  model for its opinion has reintroduced the problem gates exist to solve.
- **Parallelism = slots, not fleets.** `OLLAMA_NUM_PARALLEL` against one
  resident model (shared weights, per-slot KV) instead of multiple loaded
  models. On 24GB with Teams resident, two large models = swap-storm.
- **Repo root is the plugin.** `.claude-plugin/plugin.json` + root `skills/`,
  `agents/`, `hooks/` means installing the plugin ships the whole system; other
  harnesses take the same files via `INSTALL.md` paths instead.
- **Fail open on infrastructure, fail closed on evidence.** Hooks that can't
  parse allow the action (never brick the session); gates that can't run say
  SKIP (never fake a pass). Opposite defaults, same reason: honesty about what
  was actually checked.
