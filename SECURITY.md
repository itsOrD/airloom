# Security model

airloom runs a frontier model as orchestrator over cheap local workers on **one
machine**. This document is honest about what that does and does not protect,
because the repo's whole thesis is that safety should be *structural* — and the
first structural move is telling you exactly where the structure ends.

## Threat model

**In scope** — the adversaries airloom is designed to survive:

- **Malicious or compromised content** the system ingests: contractor code you
  review or explain, worker-model output, task files from a cloned repo, briefs.
- **Misbehaving models**: a local worker that overclaims, loops, or emits
  prompt-injection payloads aimed at the orchestrator.

**Out of scope** — airloom is not a sandbox and does not pretend to be:

- A local attacker who already has shell access on your machine (they've won).
- Defending against code you *choose* to build/run through the gates (see §1).
- Multi-tenant or network isolation — there is one user, one machine.

The single most important sentence: **the real security boundary is your
harness's permission system plus branch/worktree isolation, not any script in
this repo.** Everything below is defense-in-depth on top of that boundary.

## Residual risks (design facts, not bugs)

### 1. Gates execute the untrusted code they judge — the biggest surface

Deterministic gates are airloom's evidence layer, and "deterministic" here means
"run the real toolchain." That toolchain executes attacker-influenceable logic:

- `gates/csharp.sh` runs `dotnet build`, which executes **MSBuild targets,
  pre/post-build events, source generators, and NuGet restore** baked into any
  `.csproj`/`.targets` in the tree. With `AIRLOOM_GATE_TEST=1`, `dotnet test`
  runs the compiled worker code outright.
- `gates/docker.sh` (when `AIRLOOM_GATE_DOCKER_BUILD=1`) runs `docker build`,
  executing **Dockerfile `RUN` steps** — container-isolated, but still
  attacker-directed (can exfiltrate, mount, or consume resources).
- `hooks/gate-on-write.sh` (opt-in `AIRLOOM_GATE_ON_WRITE=1`) walks *up* the
  directory tree to the nearest `.csproj` and builds it — so a malicious
  `.csproj` planted high in a cloned hostile repo can fire on your next
  unrelated `.cs` edit.

**Gating a compromised artifact = arbitrary code execution on your machine, by
design.** This cannot be scripted away; it is inherent to using compilers as
evidence. Mitigations:

- **Never point airloom gates at untrusted code you are unwilling to execute.**
- When reviewing external contributions, run the build/test gates inside a
  **throwaway container, VM, or a sandbox user account** — never as the operator.
- The eval harness already defaults `docker` to **lint-only**
  (`AIRLOOM_EVAL_DOCKER_BUILD=0`); keep it that way unless you trust the tasks.

### 2. `hooks/guard.sh` is an accident blocklist, not a boundary

The `PreToolUse` guard blocks a few catastrophic-and-*accidental* patterns
(`rm -rf` at roots/`.git`, force-push to `main`). It is trivially bypassed by an
adversarial or injected model — variable indirection, `xargs`, `find -delete`,
`$(printf …)`, `base64 | sh`. It also **fails open** on any uncertainty (missing
`jq`, unparseable input), which is the correct choice for an accident-guard but
means it must never be relied on against a determined actor. The guard's own
header says this; believe it. (As of the security pass it at least prints a
one-line stderr warning when it disables itself, so a broken `jq` isn't silent.)

### 3. The orchestrator is both the injection target and the last defense

Every anti-injection guarantee in airloom reduces to *"the strong model treats
ingested text as data."* Unlike JSON-shape validation (which the bridge
enforces mechanically) or build correctness (which the gates enforce), there is
**no mechanical enforcement** that the orchestrator won't obey an imperative
buried in worker output, a gate `detail` string, or the code under review. This
is the one place the loop's "discipline is structural" thesis has an
*unstructured* hole. It is called out in `policy/orchestrator.md`,
`skills/conduct/SKILL.md`, and `skills/mentor/SKILL.md` precisely so the model
holds the disposition deliberately — but a disposition is what it remains.

The bridge's envelope separates *what happened* (transport/conformance) from
*what the worker claims* (the contract JSON). That defeats **fabrication** (a
worker lying that it succeeded) — it does **not** defeat **injection** (a worker
embedding imperatives). Don't mistake one for the other.

### 4. Cloning and running is a trust decision

Following the README means running `install.sh`, `install.sh env`, the bridge,
the gates, and — once `/plugin install` — the **hooks on every tool call of
every session thereafter**. These are all plain repo shell. A tampered checkout
or a merged malicious PR to any of them is silent, session-wide code execution.
This is standard for any shell/plugin repo, but the hooks specifically convert
"repo tampering" into "runs on every tool call." Recommended: **pin to a
reviewed commit**, and re-review `hooks/*.sh` and `ollama/install.sh` before
installing an update.

### 5. Hostile model pull (typosquatting)

`ollama/models.conf` tags are pulled with `ollama pull` and baked into role
models. A tag you paste from an untrusted source (a forum, a fork's README)
could be an ollama.com namespace typosquat whose weights or baked `SYSTEM`
prompt act as a persistently prompt-injected "worker" feeding poisoned output
back through the bridge. **Use only model tags you have verified on
ollama.com.** (Tag *strings* are now charset-validated on install — see below —
but that stops injection, not a legitimately-named malicious model.)

## What the security pass hardened (fixable bugs, fixed)

These were live findings, now closed:

- **`install.sh` parses `models.conf`, never `source`s it.** The file the docs
  invite you to hand-edit is data, not code — a config-only PR can no longer be
  RCE-on-install. Every tag is validated against the ollama charset
  (`A-Za-z0-9._:/@-`), which also neutralizes a `sed`-delimiter file-overwrite
  primitive in Modelfile rendering.
- **`install.sh env` allowlists keys** before `launchctl setenv`. Only known
  `OLLAMA_*` knobs are applied to the login-session environment; a tampered
  `serve.env` can no longer plant `DYLD_INSERT_LIBRARIES`, `PATH`, etc. into
  every GUI app. (`OLLAMA_HOST` is allowed but note that setting it to
  `0.0.0.0` exposes your model server to the LAN — a deliberate choice, not a
  default.)
- **The bridge stages large brief/output text in temp files**, so worker output
  can neither blow `ARG_MAX` nor produce a malformed/empty envelope.
- **Gates emit JSON without depending on `jq`** and strip control characters in
  the fallback path, so a gate `detail` echoing hostile bytes can't produce
  invalid JSON that breaks the orchestrator's parse.
- **Hooks warn on stderr when they fail open** (missing `jq`), so a disabled
  guard is noisy rather than silent.

## Reporting a vulnerability

This is a personal, single-machine tool with no network service, so there is no
security SLA. If you find something, open an issue (or, for anything you'd
rather not post publicly, contact the repo owner via their GitHub profile).
Please include a concrete reproduction and the realistic harm on the stated
one-machine threat model.
