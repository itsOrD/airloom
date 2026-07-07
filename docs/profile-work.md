# Work profile — VS Code + Copilot Enterprise Opus + local workers

One machine: the M5 Air. One remote call: Copilot's API, where your Opus (1M)
lives. Everything else is local. As of mid-2026, **native VS Code Copilot does
the whole airloom pattern with no extra tooling** — custom agents, parallel
subagents, per-agent model pinning, and local Ollama models via BYOK.

## Day 0 — two things to confirm before you *rely* on this design

(Gate 1 you can check right now in browser settings; Gate 2 is a five-minute
smoke test to run once the Install + Wire-the-agents steps below are done —
verify it before you build any real workflow on top of subagent routing.)

1. **BYOK policy.** Settings gate: *"Bring Your Own Language Model Key in VS
   Code"* in your org's Copilot policies (github.com). It is **enabled by
   default** (GA for Business/Enterprise since 2026-04-22) — verify IT hasn't
   disabled it. If they have: ask (GitHub's own default is ON, an easy case to
   make), or ask for admin-managed **Enterprise BYOK** (centralized keys,
   preview since 11/2025) as the softer alternative.
2. **Subagent → local smoke test.** The per-agent model plumbing is new (the
   explicit subagent model parameter landed ~v1.117; frontmatter pinning was
   buggy as recently as Jan 2026). Before building on it: pin a trivial
   `.agent.md` to an Ollama model, dispatch it from chat, and **confirm in the
   Ollama server log that the local model actually served the request.** Do not
   skip this; a silent fallback to a hosted model would burn credits and look
   identical in the chat UI.

Also relevant: your org **blocked the GitHub/Copilot CLI**. This profile never
touches it. Resist the temptation of opencode — GitHub officially supports it
(Jan 2026 partnership), but reaching Copilot models through a terminal client
your org's CLI-block was meant to prevent reads as circumvention, usage is
itemized **per client** in the org's billing exports, and per-client-ID
allowlists mean it may already be blocked server-side. If you want it, get IT
sign-off in writing first.

## Install (all local, no accounts beyond your existing GitHub login)

```sh
# NOTE two different floors below: the SERVER needs Ollama ≥ 0.31.1 (qwen3.5
#   tool templates); the VS Code EXTENSION integration needs ≥ 0.18.3. 0.31.1
#   satisfies both, so just install current Ollama.
# 1. Ollama ≥ 0.31.1 (fixes qwen3.5 tool templates): download from ollama.com
#    or `brew install ollama`. Anonymous pulls; no account.
# 2. This repo:
git clone <your-fork-of-airloom> && cd airloom
ollama/install.sh            # pulls roster, creates airloom-* roles, smoke-tests
ollama/install.sh env        # applies serve.env via launchctl; restart Ollama
ollama/install.sh --with-heavy   # optional 14B tier (9GB — read the roster notes)
# 3. Gates for your stack (via your approved software channels):
#    dotnet SDK, hadolint, kubeconform, jq
# 4. Official Ollama VS Code extension, then:
ollama launch vscode         # registers local models in the Copilot model picker
```

Extension-path version floors as of this writing (per Ollama's docs — re-check
them at install time): Ollama ≥ 0.18.3, VS Code ≥ 1.113, Copilot Chat ≥ 0.41.0.
BYOK covers **chat + agents only** — never inline completions —
and local-model usage consumes **zero** Copilot AI credits (relevant since the
June 2026 switch to token-metered credits: an Enterprise seat includes ~$39/mo
of credits (temporarily raised to ~$70/mo through Sep 1, 2026), and Opus burns
them fast. Local workers cost $0 of that — which is how you stay inside the
allowance).

## Wire the agents

Create `.github/agents/` in your working repo. Four files:

**`orchestrator.agent.md`** — the conductor. Model: your best Opus (use an
ordered fallback array, e.g. `["Claude Opus 4.6 (1M)", "Claude Opus 4.6"]` —
match the exact picker names). Body: paste `skills/conduct/SKILL.md`'s body, or
a pointer to it plus `policy/orchestrator.md`. Give it `agents: [worker-fast,
worker-coder, skeptic]` as its dispatch allowlist. **This agent must be your
main/selected agent** — VS Code caps a subagent's model at the main agent's
cost tier: request a *costlier* model for a subagent and it silently downgrades
to the main model rather than erroring. That rule is harmless here (Opus is the
most expensive thing in play, and every worker you dispatch is cheaper), but it
means the design only works with Opus in the main seat — put a cheap model
there and your "workers" would all silently become that cheap model too.

**`worker-fast.agent.md`** / **`worker-coder.agent.md`** — model pinned to
`qwen3.5:2b` / `qwen3.5:4b`. Note `qwen3.5:4b` is the in-editor lane's extra
pull — the default roster install doesn't include it: `ollama pull qwen3.5:4b`
(3.4 GB). (**Not** qwen2.5-coder: in-editor agent mode needs
native tool-calling, which is qwen3.5's strength and qwen2.5-coder's known
weakness; models without tool support don't even appear in the agent picker).
Body: paste `agents/worker.md`'s body (the brief-execution rules). Keep each
agent's toolset under ~5 tools — small Qwen models silently degrade beyond that.

**`skeptic.agent.md`** — model pinned to `qwen3.5:9b` if RAM allows, else the
orchestrator's own model at a stern prompt. Body: `agents/skeptic.md`'s body.

Then work in chat with the orchestrator agent selected: it decomposes, fires
subagents in parallel (`runSubagent`), and gates what comes back.

## The second worker lane: the terminal bridge

The in-editor lane above is for interactive fan-out. For **batch C# codegen**
— single-file implementations, test scaffolds, YAML/JSON transforms — the
orchestrator instead writes a brief and runs, in the integrated terminal:

```sh
bridge/ollama-task.sh run --role coder --brief brief.md --contract   # qwen2.5-coder:7b
gates/gate.sh auto <artifact>                                        # evidence
```

This lane is text-in/artifact-out, so it can use the **C#-strongest** models
(qwen2.5-coder:7b/14b — MultiPL-E C# 80.3/84.2, the only hard C# numbers in
class) whose weak tool-calling doesn't matter here. RAM preflight is built in.
The orchestrator chooses lanes per the routing table in `policy/orchestrator.md`.

## Fallback ladder if the native route is blocked

1. BYOK disabled → ask IT (default-ON posture; or Enterprise-managed BYOK).
2. MCP Ollama bridge (an "ollama" tool the Opus agent calls) — but the *"MCP
   servers in Copilot"* Enterprise policy is **disabled by default**; needs an
   admin enable. Hobby-grade servers; workable, not lovely.
3. Kilo Code or ZooCode (Roo's official successor; Roo archived 5/2026) —
   FOSS orchestrator modes with Ollama workers; their route to your Copilot
   Opus (experimental VS Code LM API) is documented-unstable and a policy gray
   area. Fine local-only; shaky as the Opus seat.
4. opencode — only with written IT sign-off (see above).

Dead ends, so you don't re-research them: Continue.dev (Cursor acqui-hire,
archived 6/2026), Aider (maintenance mode), Goose/Crush/Zed (can't hold a
Copilot entitlement; Crush isn't OSI-FOSS anyway).

## Honest limits

- The whole plan sits on two org policies (BYOK on, CLI blocked-but-irrelevant)
  and GitHub can change client/model allowlists server-side without notice.
  The bridge lane + gates keep working regardless — they're yours.
- 1M-context Opus is what you have in the picker today; treat context as a
  budget either way (curated briefs beat giant pastes even at 1M — see
  `policy/rigor.md` §6).
- In-editor subagent-to-BYOK-model routing is fresh plumbing (hence the Day-0
  smoke test). If it regresses in an update, the terminal bridge lane is the
  stable floor.
