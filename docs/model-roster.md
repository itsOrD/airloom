# Model roster — evidence and upgrade protocol

Verified 2026-07-06 against ollama.com download sizes, HuggingFace config.json
files, and the issue trackers cited below. When this file and reality disagree,
reality wins — re-verify, then update `ollama/models.conf` (one line per role)
and re-run `eval/run-eval.sh`.

## The roster

| Role | Model | Q4 size | KV/token (fp16) | Max ctx | Why |
|---|---|---|---|---|---|
| fast | `qwen3.5:2b` | 2.7 GB | 12 KiB (hybrid: 6/24 layers grow) | 256K | Native tool calling + instruction-following; tiny KV |
| coder | `qwen2.5-coder:7b` | 4.7 GB | 56 KiB (full attn, 28L × 4KV) | 32K | Best published C# in class: MultiPL-E C# **80.3** |
| reviewer | `qwen3.5:9b` | 6.6 GB | 32 KiB (hybrid: 8/32 layers grow) | 256K | Best all-round local agent model that fits (LCB v6 65.6, BFCL-V4 66.1); cheap long-context reads |
| heavy | `qwen2.5-coder:14b` | 9.0 GB | **192 KiB** (full attn, 48L × 8KV) | 32K | Highest C# score runnable here: **84.2** (beats its own 32B sibling's 82.9). Keep ctx at 8K; solo only |

**The design bet, stated plainly:** airloom's bridge lane is text-brief-in /
artifact-out — no native tool calls — so the coder tiers can use the
qwen2.5-coder family, whose weak/fragile harness tool-calling (e.g. Cline
issue #10843: valid JSON tool calls ignored → retry loops) never fires, while
its C# strength (the only hard C# numbers in this class) is fully banked. For
**harness-embedded** workers that must call tools (VS Code custom agents, Kilo
modes), use `qwen3.5:4b` (3.4 GB) / `qwen3.5:9b` instead — and keep toolsets
under ~5 tools (Qwen models silently fall back to XML-in-content beyond that;
goose#6883).

## Alternates worth knowing

- **`qwen3.5:4b`** (3.4 GB) — the best always-fits agentic worker; the swap-in
  if you consolidate to one family.
- **`granite4.1:8b`** (5.3 GB, Apache-2.0, 128K) — IBM's "boring but reliable"
  tool/JSON worker; strong structured-output training; no C# benchmark found.
- **`gemma4:12b`** (7.6 GB, 256K) — modern heavy alternative; Ollama v0.31.1
  added multi-token prediction for it (large decode gains *reported* — MTP can
  legitimately beat the single-token bandwidth ceiling by emitting several
  tokens per memory pass, but the figure is unmeasured here); license is
  Google's custom Gemma terms by history — verify before work use.
- **`phi4-mini`** (2.5 GB, MIT) — fast-tier fallback.
- **`qwen3-coder:30b-a3b`** (19 GB MoE) — impossible at work (arithmetic:
  ~6-10 GB free), viable solo on the personal profile. All 30B resident; ~3B
  active. There is **no small dense Qwen3-Coder** — the coder line is MoE-only;
  Qwen's small-model agentic duty moved to the general Qwen3.5 line.
- Dead ends at this budget: Qwen3-Coder-Next (52 GB), Qwen3.6 (17-21 GB),
  Devstral 2 / devstral:24b (14 GB+), gpt-oss:20b (13 GB+).

## KV-cache constants (from config.json — cite these when colleagues doubt you)

```
KV bytes/token = 2 (K,V) × growing-attn layers × KV heads × head_dim × bytes/elem
qwen3.5:9b   32L total, 8 grow (interval 4), 4 KV heads, head_dim 256 →  32 KiB/tok
qwen3.5:4b   32L total, 8 grow,              4 KV heads, head_dim 256 →  32 KiB/tok
qwen3.5:2b   24L total, 6 grow,              2 KV heads, head_dim 256 →  12 KiB/tok
q2.5-coder:7b  28L all grow,                 4 KV heads, head_dim 128 →  56 KiB/tok
q2.5-coder:14b 48L all grow,                 8 KV heads, head_dim 128 → 192 KiB/tok
gemma4:12b   48L: 8 global grow + 40 sliding-window(1024) ≈ fixed 335MB → 64 KiB/tok
```
The 2026 lesson inside those numbers: **hybrid attention decoupled context cost
from model size** — a 9B with a sixth of a 14B's per-token KV. Cache scales
with architecture, not parameters.

## Operational rules (each one traceable to a verified issue)

1. **Ollama ≥ 0.31.1** — earlier versions mis-template qwen3.5 tool calls
   (ollama#14745, #14493).
2. **Pin one context per role** (the Modelfiles do). A request whose `num_ctx`
   differs from the loaded runner forces a full unload/reload (ollama#9749).
3. **Flash attention + q8_0 KV**: the new engine allowlists architectures
   (qwen3*/gemma3/gptoss/mistral3 confirmed; ollama#13337). On a non-allowlisted
   arch, q8_0 **silently falls back to f16** — your KV budget doubles quietly.
   Check the server log on each model's first load; budget f16 for the
   qwen2.5-coder roles until you've seen otherwise.
4. **Preflight before load**: `sysctl -n kern.memorystatus_vm_pressure_level`
   must be 1 (2=warn, 4=critical — values verified against XNU source), free
   ≥30%. `bridge/ollama-task.sh preflight` does this. Known tension, on
   purpose: 30% of 24 GB ≈ 7.2 GB, the *top* of the work profile's normal
   6-10 GB free band — so at the tight end the default refuses local dispatch.
   That refusal is the conservative call (loading 5 GB into 6 GB free is how
   swap-storms start), but it's a dial, not a law: `AIRLOOM_MIN_FREE_PCT=25`
   is reasonable for the fast tier, and the free % counts purgeable memory,
   so it usually reads higher than Activity Monitor's "free".
5. **MLX on this machine**: Ollama's MLX backend needs >32 GB — a 24 GB Mac
   silently stays on llama.cpp/Metal even for `-mlx` tags. FOSS route if you
   want the ~5-25% dense-model decode gain: `mlx-lm` server (MIT) with
   mlx-community 4-bit builds. LM Studio works but is proprietary.
6. **Speed expectations**: decode is bandwidth-bound — 153 GB/s (M5 Air) over
   4.7 GB of weights ≈ 30 tok/s ceiling for the 7B. Distrust bigger claims.

## Upgrade protocol (when the next model family drops)

1. Re-verify: size on ollama.com, license, KV constants from config.json,
   tool-calling issues in the harness trackers.
2. Change the one line in `ollama/models.conf`; `ollama/install.sh`.
3. `eval/run-eval.sh` — compare scorecards. The new model earns a role by
   beating the incumbent's gate pass-rate on YOUR ten tasks, not a leaderboard.
4. Update this file's table + the teach page's MODELS array; note the date.
