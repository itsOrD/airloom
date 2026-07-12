# Quickstart

Fresh clone to your first gated local task in about ten minutes. Everything runs
on your one machine; nothing needs an account beyond the GitHub login you
already have. If a step's tool is missing, airloom degrades to a loud `SKIP`
rather than a silent lie — you can start with just `jq` + Ollama and add the
stack gates later.

## 0. Prerequisites (2 min)

```sh
# Required for everything (macOS ships no jq):
brew install jq

# Ollama ≥ 0.31.1 — the local model server (no account, anonymous pulls):
#   download the app from https://ollama.com/download, or:
brew install ollama

# Optional stack gates — install the ones your work touches; missing ones SKIP:
brew install hadolint kubeconform      # Dockerfile lint · k8s schema validation
#   dotnet SDK: https://dotnet.microsoft.com/download  (C# build/test gate)
```

Verify: `jq --version` and `ollama --version` should both print.

## 1. Install the roster + server tuning (3 min, mostly download)

```sh
cd airloom
ollama/install.sh          # pulls fast/coder/reviewer, creates airloom-* roles, smoke-tests
ollama/install.sh env      # applies serve.env (flash-attn, q8_0 KV, 2 slots) via launchctl
#   → then restart Ollama (quit the menu-bar app and reopen)
ollama/install.sh --with-heavy   # optional: also pull the 14 GB escalation tier
```

`models.conf` is the **only** file that names base models — the installer parses
it (never executes it) and validates every tag. To swap a model later, edit that
one line and re-run `install.sh`.

Sanity check the bridge:

```sh
bridge/ollama-task.sh health        # lists installed airloom-* roles
bridge/ollama-task.sh preflight     # exits 0 if RAM pressure is normal and free ≥ 30%
```

## 2. Run one local task by hand (2 min)

This is the whole system in miniature: brief in → worker → gate → evidence.

```sh
# Ask the coder role for a C# extension method, as a contract-shaped envelope:
echo 'Write a C# static class StringExtensions in namespace Airloom.Demo with a
public method Truncate(this string? value, int maxLength): null/empty → string.Empty;
maxLength < 0 → ArgumentOutOfRangeException; else the first maxLength chars.
Output only the C# file, no fences.' \
| bridge/ollama-task.sh run --role coder --brief - --contract | tee /tmp/out.json | jq '.transport, .conformance, .metrics'

# Pull the artifact out of the envelope and gate it (needs the dotnet SDK; else SKIP):
jq -r '.contract.output // .raw_output' /tmp/out.json > /tmp/Generated.cs
mkdir -p /tmp/demo && cp eval/fixtures/EvalProj/EvalProj.csproj /tmp/demo/ && cp /tmp/Generated.cs /tmp/demo/
gates/gate.sh csharp /tmp/demo        # → {"gate":"csharp","status":"PASS|FAIL|SKIP","detail":...}
```

If the gate says `FAIL`, that's the loop working — its `detail` is exactly what
an orchestrator would quote back to the worker as a correction. If it says
`SKIP`, the dotnet SDK isn't installed; the artifact was *not* verified, and
airloom says so rather than pretending.

## 3. Baseline your models (3 min)

```sh
eval/run-eval.sh                    # 10 stack tasks → a scorecard
eval/run-eval.sh --only 05          # or just one (05 = a JSON transform)
```

The scorecard reports first-attempt gate pass/fail/**skip** per task. Skips are
missing tools, **not** successes — install the matching gate and re-run. This is
how "is my local model good enough?" becomes a number instead of a vibe: if a
task class fails repeatedly, route it up a tier (see the routing table in
[`policy/orchestrator.md`](policy/orchestrator.md)).

## 4. Wire the orchestrator

Now hand the dispatching to your strong model. Same loop, different seat:

- **Personal machine (Claude Code):**
  ```
  /plugin marketplace add <you>/airloom
  /plugin install airloom@airloom
  ```
  You get `/airloom:conduct` (run the loop), `:brief`, `:gate`, `:mentor`, the
  worker/skeptic/local-runner subagents, and the safety hooks. Full notes:
  [`docs/profile-personal.md`](docs/profile-personal.md).

- **Work machine (VS Code + Copilot Enterprise, no GitHub CLI):** two Day-0
  checks then custom `.agent.md` agents pinned to Ollama models, dispatched by an
  Opus main agent. Step-by-step: [`docs/profile-work.md`](docs/profile-work.md).

## 5. Learn the physics

```sh
open docs/teach/index.html
```

An interactive field guide: a live RAM/KV-cache calculator, a quantization
explorer, the honest thermal story, and a step-through of the gate loop — enough
to explain every design choice to a skeptical colleague. Talking points with
backup: [`docs/talking-points.md`](docs/talking-points.md).

---

**One safety note before you point this at real code:** the gates run your
actual toolchain (`dotnet build`, `docker build`), so they *execute* the code
they judge. That's fine for your own work; for untrusted external contributions,
read [SECURITY.md](SECURITY.md) first and gate them in a throwaway container or VM.
