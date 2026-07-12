# Personal profile — Claude Code Opus 4.8 + hosted and local workers

Same machine class, no IT reservation, and the orchestrator seat is simply
Claude Code (pin ≥ v2.1.200 — a few versions past the ~v2.1.196 subagent-model
fix, for margin). Opus 4.8 (1M) conducts; delegation goes down
three lanes, cheapest adequate tier first (`policy/orchestrator.md`).

## Install

```sh
git clone <your-fork-of-airloom> && cd airloom
ollama/install.sh && ollama/install.sh env      # local roster + server tuning
# In Claude Code:
#   /plugin marketplace add <you>/airloom
#   /plugin install airloom@airloom
```

The plugin ships the four skills (`/airloom:conduct`, `:brief`, `:gate`,
`:mentor`), the three subagents, and the hooks (Bash guard; JSON/YAML
gate-on-write; opt-in strict stop guard via `AIRLOOM_STRICT=1`; C# build-on-edit
via `AIRLOOM_GATE_ON_WRITE=1`).

**Plugin caveat (verified against docs):** agents distributed via plugin
silently ignore `hooks`, `mcpServers`, and `permissionMode` frontmatter.
airloom's agents deliberately use none of those, so nothing is lost — but if
you customize them to need those fields, copy the file into `.claude/agents/`
instead of editing the plugin copy.

## The three delegation lanes

| Lane | Mechanism | Use for |
|---|---|---|
| **Hosted cheap** | `airloom-worker` (Sonnet) / `airloom-skeptic` (Sonnet, high effort) subagents | Nontrivial-but-delegatable implementation; all adversarial review |
| **Local via runner** | `airloom-local-runner` (Haiku plumbing agent) → `bridge/ollama-task.sh` | High-volume mechanical work, private/offline work, C# batch codegen — anything where free beats fast |
| **Local direct** | orchestrator runs the bridge itself in Bash | One-off local dispatches where a runner agent is overhead |

Model resolution for subagents, as of this writing (re-verify against current
docs when the harness updates): `CLAUDE_CODE_SUBAGENT_MODEL` env →
per-invocation param → agent frontmatter → inherit. Frontmatter `model:` had a
period of being ignored (fixed around v2.1.196 per changelog) — hence the
version pin above.

## Local roster notes specific to this profile

- Same `ollama/models.conf` roster. With no IT reservation you have more
  headroom: the **reviewer (qwen3.5:9b)** fits comfortably, and **heavy
  (qwen2.5-coder:14b)** is genuinely usable with the browser closed.
- **qwen3-coder:30b-a3b (19GB Q4)** is viable here *solo* — quit heavy apps
  first, and know that quality-per-hour still usually favors a hosted Sonnet
  worker. Use it for bulk, private, or offline batches, not as the default.
- **Full-offline mode exists:** Ollama ≥ 0.14 speaks the Anthropic Messages API
  natively, so `ollama launch claude` (or `ANTHROPIC_BASE_URL=http://localhost:11434
  ANTHROPIC_AUTH_TOKEN=ollama ANTHROPIC_API_KEY=""`) runs *Claude Code itself*
  on a local model. Ollama's guidance: ≥64K context; their recommended models
  are the larger coder/MoE tiers. On 24GB that means qwen3.5:9b at 64K
  (~6.6GB + ~2GB KV) with apps closed. Treat as an offline/travel mode, not
  the daily driver — and note open issue ollama#13949 (count_tokens 404s
  behind Docker/reverse proxies) if you containerize.

## Quality expectations

Run the eval (`eval/run-eval.sh`) after install and keep the scorecard. On this
profile you also have the luxury of comparing lanes: dispatch the same task
class to the local coder and a Sonnet worker for a week and let bounce-rates —
not vibes — set the routing table. The joy target from `policy/rigor.md` holds:
you should never be reviewing slop; if a lane sends you slop, the loop (briefs,
gates, skeptic) is misconfigured before the model is guilty.
