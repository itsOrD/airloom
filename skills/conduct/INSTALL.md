# Installing `conduct`

The skill is one Markdown file; hosts differ only in where it goes and what
invokes it. Repo paths inside it (`policy/`, `gates/`, `bridge/`) assume the
airloom repo is checked out somewhere the host's shell can reach — set
`AIRLOOM_ROOT` or adjust paths if you relocate pieces.

| Host | How |
|---|---|
| **Claude Code** (plugin, recommended) | `/plugin marketplace add <you>/airloom` then `/plugin install airloom@airloom` — this skill becomes `/airloom:conduct`, and the agents + hooks come with it. |
| **Claude Code** (personal skill) | Copy `skills/conduct/` to `~/.claude/skills/conduct/`. |
| **VS Code — GitHub Copilot** | Create a custom chat mode (`.github/chatmodes/conduct.chatmode.md`), body = this SKILL.md body; set the mode's model to your strongest (the orchestrator must be the strong one). Workers are reached via the bridge script in the terminal. |
| **Cline / Kilo Code / ZooCode** | Paste the body into the orchestrator-mode custom instructions (Kilo/ZooCode: the Orchestrator mode; Cline: workspace rules `.clinerules`. (ZooCode is Roo Code’s official successor — Roo was archived 5/2026)). Pin that mode to the strong model; pin worker modes to local. |
| **opencode** | Add the body to `AGENTS.md` under an orchestrator agent whose model is the strong one; define worker agents on local models. |
| **Prompt-only floor** | Paste the body at session start and follow it by hand — dispatch via `bridge/ollama-task.sh` yourself. The loop survives; only the automation sugar is lost. |

Requires on PATH for full function: `jq`, `curl`, the airloom `gates/` +
`bridge/` scripts, and an Ollama server for local tiers. Degrades gracefully:
without local models, route every task to hosted tiers or yourself — the loop
and the ladder still apply.
