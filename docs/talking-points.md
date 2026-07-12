# Talking points — the ten sentences, with backup

Each sentence is meeting-ready as-is; the paragraph under it is what you say
when someone pushes back. All numbers verified July 2026 (`docs/model-roster.md`
carries the citations).

1. **"We quantize weights to Q4_K_M — the accuracy-per-gigabyte knee — and the KV cache to q8_0 where the engine supports it, which is effectively lossless."**
   Q4_K_M is ~4.7 effective bits: k-quants keep the important weights at higher
   precision and squeeze the rest, so you pay ~¼ of FP16's RAM for a small,
   usually invisible quality cost. Below 4 bits, code quality degrades visibly.
   "Effectively lossless" for the q8_0 cache is a measured claim, not a vibe —
   published perplexity deltas from 8-bit KV are ~0.002-0.05, below the noise
   floor of conversational use. The "where supported" clause is load-bearing:
   the runtime allowlists KV quantization per architecture, and our
   C#-specialist workers may silently run f16 cache — we budget their RAM as if
   they do.

2. **"On 24 GB of unified memory the constraint is RAM, not compute — so a 30B MoE doesn't help: it activates ~3B per token but all 30B sit in memory."**
   MoE thins the *compute* per token (speed of a small model), not the
   *footprint* (19 GB at Q4). With the IT reserve and Teams/Outlook/browser
   resident we have ~6-10 GB free. The arithmetic ends the debate.

3. **"KV cache scales with architecture, not parameter count — hybrid attention is why a 9B's cache can be a sixth of a 14B's."**
   Per token: 2 (K and V) × *cache-growing* layers × KV-heads × head-dim × bytes.
   Then × context × slots for the total. The subtlety is "cache-growing layers":
   GQA shares KV heads, and 2026's hybrid models (Qwen3.5, Gemma 4) grow KV on
   only a *handful* of their layers (the rest hold constant-size state), so you
   can't just multiply by the layer count. Worked, fp16: Qwen3.5-9B = 2×8×4×256×2
   = 32 KiB/token (8 growing layers, not 32); Qwen2.5-Coder-14B = 2×48×8×128×2 =
   192 KiB/token (all 48 grow). Both straight from config.json.

4. **"Parallelism for us means slots against one resident model — shared weights, per-slot KV — never two loaded models."**
   `OLLAMA_NUM_PARALLEL=2` costs one extra KV allocation. A second 5 GB model
   costs 5 GB and a swap-storm during someone's standup.

5. **"Decode is bandwidth-bound: 153 GB/s over ~5 GB of weights is a ~30 tok/s ceiling for our 7B — and that class barely thermal-throttles at all."**
   The mechanism, because someone will ask: generating each token reads *every*
   weight from memory once, so throughput ≈ memory bandwidth ÷ resident model
   size — 153 GB/s ÷ ~4.7 GB ≈ 30 tok/s, a hard ceiling no cooling can lift.
   Thermal is the *other* axis: the horror stories (20-41% loss) belong to
   20 GB-class models on marathons; the chassis-level worst case is ~23%
   sustained-GPU loss under synthetic stress, and LLM-scale reports show little
   measurable throttle for the 7-8B class — they don't saturate the envelope.
   We size tasks as bursts anyway — short leaf tasks are better briefs.

6. **"Local models are cheap labor, not cheap judgment: the strong model is the gate, and nothing merges on a worker's claim — only on compiler, test, and schema evidence."**
   A 7B reports success whether or not it succeeded. So the loop is built so
   un-rigorous work cannot exit it: deterministic gates produce the evidence,
   the frontier model reads the evidence, verdicts are journaled.

7. **"Every dispatch is a one-page contract: curated context, checkable acceptance criteria, and 'BLOCKED is a good answer'. If I can't write the criteria, it isn't delegatable."**
   Small models degrade when fed noise — 900 relevant tokens beat 20K
   loosely-relevant ones. And a worker that returns BLOCKED at the edge of its
   brief is the loop working, not failing.

8. **"Retries are capped: at most two bounces per tier with the validator's words quoted verbatim, and a repeat of the same failure shape escalates immediately — a model that failed the same way twice will fail that way forty times."**
   The ladder (fast → coder → heavy → orchestrator → abandon-and-reroute) is
   hard-coded: a bounce is only worth spending if the *second* attempt has new
   information (a changed failure), so identical failures skip straight to the
   next tier. Doom-loops are a design smell, not a model smell.

9. **"We benchmark on our own ten tasks with real gates — first-attempt pass-rates plus journaled bounce-rates set the routing table, not leaderboard numbers."**
   Public benchmarks barely test C# (Aider's polyglot doesn't include it at
   all). The eval measures first-attempt gate pass-rate per task class; live
   bounce-rates accrue in the work journal. A class that keeps failing both
   gets rerouted permanently.

10. **"A skipped check reports SKIP, never PASS — the scorecard distinguishes verified from not-looked-at, and so do we."**
    Honest coverage accounting is the cheapest rigor there is: the expensive
    version is learning in production which gates never actually ran.

**The one-sentence close:** "One machine, one remote call: a frontier model
conducts and gates, local models type, validators testify — rigor lives in the
loop, not in any single model."
