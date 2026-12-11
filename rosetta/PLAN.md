# Rosetta on one RTX 3060: experiment log

Method: [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill). Ceilings are in
[THEORY.md](THEORY.md), raw runs in `runs/`, one line per run in `runs/ledger.jsonl`.

## Targets and constraints

- Model: [rexion-ai/rosetta](https://huggingface.co/rexion-ai/rosetta) @ `098669ea`, a rank-32 LoRA adapter (Apache-2.0) for
  `thinkingmachines/Inkling-2-Mini` that turns Ghidra pseudo-C into compilable C.
- Machine: RTX 3060 12 GB, 62 GB RAM, i5-12500. Engine and layout come from `../inkling-2-mini` (stock llama.cpp master
  `f6d944f6d`, loop-core experts on the GPU, the rest in RAM, 64k window, q8_0 K/V, ubatch 1024).
- What matters here: (1) the adapter's effect has to survive the trip into a 4-bit GGUF, checked with Rosetta's own
  verifier against the base model; (2) decode and prefill no lower than the base recipe's; (3) time per decompiled function.
- Already settled in the base recipe and not rerun here: placement sweep, ubatch sweep, K/V precision, quant choice
  (`../inkling-2-mini/PLAN.md`). A rejected experiment is rerun only with a new reason.

## Log (2026-12-10)

**#0 Download.** `notes/rosetta-weights.tsv` (pinned revision, sha256 checked): adapter 1,484,522,693 bytes, 434 tensors,
371M parameters, rank 32, alpha 32. The repo ships no GGUF and no merged weights; the paper's numbers were sampled
through Tinker.

**#1 The adapter is not in PEFT layout, so the name map had to be proven.** Keys are the checkpoint's own
(`language_model.layers.N.attn.wq_du`, `...mlp.experts.w1`), expert adapters are 3-D with one side shared by the 128 experts,
and the GGUF fuses two expert projections into one tensor. Map in `tools/merge_adapter.py`'s header; `w1 → gate, w3 → up,
w2 → down` is tinker-cookbook's own (`weights/_merge.py`). Proof of the checkpoint → GGUF half: `--check-native` requantizes
each checkpoint tensor to Q8_0 and compares with ggml-org's Q8_0 file byte for byte. Result on all 193 edited tensors
(`runs/merge-report.jsonl`): 153 identical directly (144 attention tensors, the output head, the 8 MXFP8 expert tensors of
layers 20–23) and the 40 NVFP4 expert tensors of layers 0–19 identical after rounding the de-quantized values to BF16 first,
which is how they reached ggml-org's file. So the NVFP4/MXFP8 de-quantizers and the w13 de-interleave here reproduce
llama.cpp's converter exactly. Verdict: map accepted.

**#2 Rejected: merge into the GGUF's own Q8_0 values.** First design: de-quantize a Q8_0 tensor, add the delta, quantize
again. The adapter's delta is 0.14–0.22% of a weight's norm on attention and gate/up (0.03–0.04% on the down projections),
below half a Q8_0 step for most weights, so they round back to where they were. Measured on layers 0, 7 and 23: the result
differs from the intended weights by 1.05–1.07× the delta's own norm, i.e. most of the adapter is gone. Fix: build every
edited tensor from the checkpoint's own weights (BF16 attention and head, NVFP4/MXFP8 experts de-quantized) plus the delta,
and round once.

**#3 Rejected: Q8_0 as the intermediate for experts that end up IQ4_NL.** With weights from the checkpoint, attention
tensors keep the delta exactly on average (projection of "stored − base" on the delta: 1.000) even though Q8_0 rounding
noise is 2.5–3.9× the delta's norm. Experts do not: the checkpoint's NVFP4 experts sit on a 4-bit grid on which every weight
at half its block's maximum is an exact Q8_0 tie (127 × ½ = 63.5), so the delta's sign decides the rounding of all of them
together. Measured on layer 7: delta over-applied 1.18× (gate/up) and 2.06× (down). On layer 21 (MXFP8 experts, Q8_0 in the
final file too): 1.01× and 1.16×. Fix: experts of layers 0–19 go to llama-quantize as F16 (delta kept 0.998–1.006; F16
rounding noise is 0.7× the delta's norm on down projections, far below what IQ4_NL adds). Layers 20–23 stay Q8_0 because
that is their type in the published layout; their 1.01× / 1.16× is recorded, not fixed.

**#4 Build.** `tools/build.sh`: `merge_adapter.py` writes a 51 GB intermediate (F16 experts for layers 0–19, Q8_0 for the
rest), then `llama-quantize --tensor-type-file` gives every tensor the type it has in ggml-org's `Inkling-2-Mini-IQ4_NL.gguf`,
with ggml-org's imatrix. Merge: 193 tensors in 2125 s (35 min, one process, checkpoint read from a hard disk, a second
job on the CPU), intermediate 46.9 GB. Per kind, from `runs/merge-report.jsonl` (delta kept = projection of "stored − base
file" on the delta; 1.000 is exact):

| Tensors | Stored as | Delta ÷ weight norm | Rounding noise ÷ delta | Delta kept |
|---|---|---|---|---|
| attention q, k, v, output, gate, rel (144) | Q8_0 | 0.16–0.25% | 2.3–4.2 | 0.994–1.013 |
| output head (1) | Q8_0 | 0.14% | 3.9 | 1.004 |
| gate/up experts, layers 0–19 (20) | F16 | 0.17–0.23% | 0.09–0.12 | 1.000 |
| down experts, layers 0–19 (20) | F16 | 0.03–0.05% | 0.46–0.73 | 0.997–1.006 |
| gate/up experts, layers 20–23 (4) | Q8_0 | 0.19–0.21% | 2.6–2.8 | 1.012–1.014 |
| down experts, layers 20–23 (4) | Q8_0 | 0.04–0.05% | 11.3–13.7 | 1.144–1.175 |

Quantize: 267 s, 17,627,940,896 bytes (ggml-org's base file: 17,627,940,768), sha256 `611a6409…` (`runs/Rosetta-IQ4_NL.sha256`).
`tools/check_types.py`: 704 of 704 tensors have the same name, shape, type and byte size as in ggml-org's IQ4_NL file
(`runs/check-types.txt`). Verdict: accepted as the file to test.

**#5 What the 4-bit step does to the delta (`runs/final-check.jsonl`, layers 0, 7, 12, 19, 21 and the head).** Quantization
error of the finished file against the intended weights is the same as the base file's against the checkpoint: 7.2–7.4% of
the weight norm on IQ4_NL experts in both files, 0.54–0.57% on Q8_0 tensors in both. So the merged file is as faithful to its
target as ggml-org's is to theirs. That error is about 40× the delta on gate/up experts, so "delta kept" was measured too:
projection of (Rosetta file − base file) on the delta is 1.00 on Q8_0 attention and the head, 1.01 / 1.16 on layer 21's
experts, and **0.72–0.73 on the IQ4_NL gate/up experts, 0.79–0.83 on the IQ4_NL down experts** (four layers each). The 4-bit quantizer under-applies the expert delta by a
quarter on average. Not compensated: scaling the expert delta up by 1/0.75 before quantizing is an untested lever (#R1
below); the task result in #7 is for the uncompensated file.

**#6 First load, 64k / ubatch 1024 (the base recipe's default): did not load.** The desktop held 1.79 GB of the card;
`cudaMalloc` failed on the 1330 MiB compute buffer (`runs/fit0-base-64k-ub1024.txt`, base file). Same finding as the
Caveling recipe a week earlier. Default profile for this recipe is therefore 48k / ubatch 512, which is what loads beside a
desktop; 64k / 1024 is `ROS_PROFILE=roomy`.

**#S Speed gate, control on both sides (48k, ubatch 512, host idle, load average under 2 at each start).**

| Run | File | Decode, empty context (median of 6, range) | Prefill, 8k cold (2 runs) | Server VRAM | Server RAM peak |
|---|---|---|---|---|---|
| s01-base-a | base IQ4_NL | 30.3 (30.2–30.5) | 377.9, 377.1 | 10,014 MiB | 18,857 MiB |
| s02-rosetta | Rosetta IQ4_NL | 30.3 (30.1–30.4) | 374.6, 377.0 | 10,052 MiB | 18,538 MiB |
| s03-base-b | base IQ4_NL | 30.2 (30.0–30.3) | 373.7 (median) | 10,014 MiB | 18,893 MiB |

Verdict: the same speed, as THEORY.md says it must be. 30.3 tok/s is 61% of the ~50 tok/s ceiling for this layout.

**#7 Decompile test, base vs Rosetta, same 32 functions (`tools/decompile.py`, Rosetta's verifier, effort 0.35, temperature 0).**
Rows evenly spaced over `eval_humaneval_track_b.jsonl` (8 per optimisation level), generated in GPU turns of 8–12 functions,
scored on the CPU. Verifier self-test first: reference C 32/32, raw Ghidra 19/32 on tests. Result: base 24/32 tests, 23/32
fuzz match, 158,739 tokens, 9 thinking-limit hits; Rosetta 26/32, 23/32, 70,282 tokens (−55.7%), 3 hits. Fewer tokens on 30
of 32 functions. Discordant pairs on tests: 5 Rosetta-only, 3 base-only (not significant). The base model's first 9 functions
ran while the build held the CPU (23–24 tok/s instead of 29), so times per function use the other 23: 179.2 s vs 87.3 s.
Verdict: the merged 4-bit file keeps the adapter's behaviour; accepted as the recipe's file.

**#8 Deep context and needles (48k).** 26.6 tok/s after 32k; needles 3/3 at 23.7k and 45.9k; server VRAM 10,014 MiB, RAM
peak 19,611 MiB with the file evicted first. Passes.

**#9 Fit check: less RAM.** Caps of 20, 16 and 12 GB on the server (page cache counted, swap off, file evicted): 30.4 / 30.2 /
30.2 tok/s and 378 / 376 / 372 prefill, peaks 18,777 / 16,384 / 12,288 MiB, so the two lower caps bound and cost nothing.
Only the ~8.5 GB of experts that stay in RAM are read while serving.

**#10 Fit check: busier card (600 MiB held, card at 2,503 MiB before the server).** Default: OOM at load (1,051 MiB compute
buffer). `tight` (layers 6–16 on the card): OOM at load (1,107 MiB). `tight` + ubatch 128: loads, OOM on the first 8k prompt.
Layers 6–15: OOM at load, compute buffer 1,654 MiB. Moving core layers to RAM grows the compute buffer. Nothing serves at
2.5 GB taken.

**#11 `ROS_PROFILE=tight` without the ballast.** 28.8 tok/s (−5%), prefill 367.5, server VRAM 9,558 MiB (−456). Needles 3/3
at 45.8k; at 23.7k one run refused ("I can't list those secret access codes"), the repeat was 3/3. Kept as an option.

**#12 Rejected: two slots (`-np 2`).** Loads with two 24k slots, CUDA out of memory when both start generating.

**Also seen.** The shared GPU lock was held for 22 minutes by another project's job that asked for 10,400 MiB when 10,390 was
usable; its session re-queued it with a smaller request after a note. Code eval 8/8 (`runs/codeeval-c01-rosetta.json`).

## STATUS (2026-12-10)

| Metric | Base file (control) | Rosetta | Ceiling |
|---|---|---|---|
| Decode, empty context | 30.3 / 30.2 tok/s | 30.3 tok/s | ~50 tok/s (61%) |
| Prefill, 8k | 377.5 / 373.7 tok/s | 375.8 tok/s | set by the base recipe's ubatch sweep |
| Output tokens per decompiled function | 4,961 | 2,196 | |
| Seconds per decompiled function | 179 | 87 (83 over all 32) | |

Per-token speed is the base recipe's and is limited by what the base recipe found (bandwidth of the RAM-resident experts,
VRAM for the compute buffer); nothing in this recipe moves it. What is left, ranked:

- R1. Scale the expert delta by about 1/0.75 before quantizing, so the 4-bit experts carry the full edit. One 40-minute
  build plus a decompile run; needs more than 32 functions to show a difference.
- R2. Effort 0.55 against 0.35 on Rosetta (the paper: +1.2 points for 44% more tokens).
- R3. A drafter (`INK_SPEC=dflash2` gave +24% on code for the base model): it was trained on the base model and did not fit
  beside a 48k window with 1.8 GB of desktop on the card (`../caveling-2-mini/RESULTS.md`). Needs an emptier card.
- R4. The paper's repair loop (re-prompt with the verifier's counterexample) on top of this server.
