# Installing `mentor`

Host-portable; optionally uses the local reviewer tier for cheap drafts
(`bridge/ollama-task.sh` + an Ollama server). Without local models, any cheap
hosted tier drafts instead — the verify-then-teach loop is what matters.

| Host | How |
|---|---|
| **Claude Code** (plugin) | Installed with the airloom plugin as `/airloom:mentor`. |
| **Claude Code** (personal skill) | Copy `skills/mentor/` to `~/.claude/skills/mentor/`. |
| **VS Code — GitHub Copilot** | Custom chat mode (`mentor.chatmode.md`) on your strongest model; drafts come from the bridge in the terminal or a cheap model in the picker. |
| **Cline / Roo Code / Kilo Code** | A dedicated "mentor" mode with this body as instructions; strong model pinned. |
| **opencode** | An agent entry in `AGENTS.md` on the strong model. |
| **Prompt-only floor** | Paste and run the loop by hand; skip the cheap-draft step and have the strong model both draft and self-verify in separate passes (weaker — the probe signal is lost — but functional). |

`LEARNING.md` accumulates in whatever directory you run sittings from; commit
it if you want the journal versioned.
