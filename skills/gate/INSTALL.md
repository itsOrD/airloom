# Installing `gate`

The skill file is host-portable; its teeth are the scripts in `gates/`, which
need a POSIX shell and `jq`. Per-gate tools (install what your stack uses):
`dotnet` SDK (csharp) · `hadolint`, `docker` (docker) · `kubeconform` —
`brew install kubeconform` (k8s) · `jq`/`python3` (json). Missing tools degrade
to loud SKIPs, never silent passes.

| Host | How |
|---|---|
| **Claude Code** (plugin) | Installed with the airloom plugin as `/airloom:gate`; the PostToolUse gate-on-write hook comes along and auto-validates JSON/YAML edits. |
| **Claude Code** (personal skill) | Copy `skills/gate/` to `~/.claude/skills/gate/`; clone the repo somewhere for `gates/`. |
| **VS Code — GitHub Copilot** | Paste the body into the orchestrator chat mode; the mode runs `gates/gate.sh` in the integrated terminal. |
| **Cline / Roo Code / Kilo Code** | Add to orchestrator-mode instructions; these hosts can execute the gate scripts through their command tool. |
| **opencode** | Include in `AGENTS.md`; gates run through its shell capability. |
| **Prompt-only floor** | No shell = no deterministic gates. The skill's steps 3-4 (judgment against the brief + independent review) still apply; carry "not machine-verified" forward honestly. |
