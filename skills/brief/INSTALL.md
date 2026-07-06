# Installing `brief`

Pure prompt discipline — no scripts, no dependencies. Works anywhere a skill or
standing instruction can live.

| Host | How |
|---|---|
| **Claude Code** (plugin) | Installed with the airloom plugin as `/airloom:brief`. |
| **Claude Code** (personal skill) | Copy `skills/brief/` to `~/.claude/skills/brief/`. |
| **VS Code — GitHub Copilot** | Add as a custom instruction file (`.github/instructions/brief.instructions.md`) or paste into the orchestrator chat mode's instructions. |
| **Cline / Roo Code / Kilo Code** | Append to the orchestrator mode's custom instructions / rules file. |
| **opencode** | Include in `AGENTS.md` for the orchestrator agent. |
| **Prompt-only floor** | It IS a prompt: paste it and write briefs in the chat. |

The JSON format it teaches is defined in `policy/contract.md`; keep the two in
sync if you fork the contract.
