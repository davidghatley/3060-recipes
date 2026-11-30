# Qwen3.8-27B NariQ results

- **Hardware:** RTX 3060 12 GB (~342 GB/s measured; the desktop holds ~1.0 GB), driver 615.78.08, i5-12500, 62 GB
  RAM. Weights on the Micron NVMe (`/mnt/models`).
- **Model:** [nari-labs/Qwen3.8-27B-NariQ-GGUF](https://huggingface.co/nari-labs/Qwen3.8-27B-NariQ-GGUF) @ `f886dfa75`.
  - `Qwen3.8-27B-NariQ-3.0bpw.gguf`: 10.12 GB, sha256 `1eaad934…` (the card's default).
  - `Qwen3.8-27B-NariQ-2.5bpw.gguf`: 8.44 GB, sha256 `2445372e…`.
  - `Qwen3.8-27B-NariQ-mmproj-BF16.gguf`: 0.93 GB, sha256 `8832425f…`.
  - No MTP layer in either file (no `blk.64`, no nextn keys: `runs/gguf-*.txt`).
- **Draft model:** [ggml-org/Qwen3.5-0.8B-GGUF](https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF) Q8_0 @ `004fd086`,
  requantized here to Q4_K_M (`tools/make_draft.sh`, 0.54 GB, sha256 `5ccfda0f…`).
- **Engine:** [nari-labs/nari-llama.cpp](https://github.com/nari-labs/nari-llama.cpp) branch `nariq/b12431` at
  `2644f7de4`, CUDA sm_86, built by `tools/build.sh` (`runs/build-nari.log`). Stock llama.cpp cannot load the files.
- **Harness:** `tools/srvtest.py` on llama-server's own timings. Decode is the median of 6 × 256-token code answers
  (6 × 512 with thinking on) at the card's thinking samplers (temp 1.0, top-p 0.95, top-k 20, min-p 0). Prefill is
  the median of 2 cold prompts. Every number names its batch: raw data in `runs/batches/bNN.log` and
  `runs/ledger.jsonl`, one config per run in `configs/`, log in [PLAN.md](PLAN.md), ceilings in [THEORY.md](THEORY.md).

## Verdict

The whole 27B sits on the 12 GB card with either NariQ file, and the fork's trellis kernels decode at 65% (3.0 bpw)
and 57–59% (2.5 bpw) of the bandwidth ceiling. Neither file has an MTP layer and the fork refuses DFlash/EAGLE3
drafters, so the speed comes from two kinds of speculation that the fork does allow.

- **Default (2.5 bpw, ngram-mod + a 0.8B draft model, q4_0 K/V, 64k): 41.9 tok/s** on fresh code with thinking off,
  25.7 with thinking on, 25.1 at 60k depth, ~138 when rewriting a file already in the context (b07, b11, b12).
  Needles 3/3 at 33k and 62k, codeeval 8/8.
- **Plain decode is 21.9 (3.0) / 23.0 (2.5) tok/s.** The 2.5 bpw file is only 5% faster for 17% fewer bytes: on this
  Ampere card the trellis decode is partly compute-bound.
- **Windows:** 2.5 bpw reaches 112k (q4_0, needles 3/3 at 108k, 11.6 tok/s there); 3.0 bpw reaches 40k (q4_0). With
  the draft model, 2.5 bpw keeps 64k and 3.0 bpw only 8k.
- **The two files are not the same model to within noise.** The 2.5 bpw file is KLD 0.165 (wiki) / 0.316 (code) from
  the 3.0 file and has 7.6% / 16% higher perplexity on plain text (b10), although the card reports both at BF16
  level on its agent benchmarks. q4_0 K/V costs 1/65–1/85 of that gap, so the 3.0 profile uses it to reach 40k.
- **Stock:** the card's command (`-ngl 99 -c 131072`) does not start on 12 GB (8 GB of f16 K/V). The fork's
  `run.sh` line lets `--fit` move 16–26 layers to the CPU with a 4k window, and the CPU trellis path makes that
  **1.7 (3.0) / 2.8 (2.5) tok/s**. The tuned profiles are 12.8× and 15× that (b16, b16b).
- Image input works through the BF16 projector on the CPU at no VRAM cost (~3.5 s per image, b19).

## Baseline vs tuned vs ceiling (single user)

| | Card's command | Fork's `run.sh` start (stock) | **2.5 default** | 3.0 default | Ceiling (bytes) |
|---|---:|---:|---:|---:|---:|
| Flags | `-ngl 99 -c 131072` + mmproj, f16 K/V | `--fit-target 2560` + mmproj; fit chose 3.0 `-ngl 39`, 2.5 `-ngl 49`, `-c 4096` | ngram-mod + 0.8B draft n 8, q4_0, 64k, ub 256 | ngram-mod, q4_0, 40k, ub 256 | |
| Starts on 12 GB | no: 8,192 MiB K/V buffer fails (b16) | yes, 4 slots in a 4,096 window (b16b) | yes (b12) | yes (b13) | |
| Decode d0, thinking off | – | 3.0 1.71 / 2.5 2.77 (b16b) | **41.93** (b12) | 21.90 (b13) | 3.0 33.9 / 2.5 40.6 plain |
| Decode d0, thinking on | – | – | **25.65** (b12) | 22.73 (b13) | |
| Decode deep | – | – | 25.05 at 60k (b12) | 16.38 at 37.7k (b13) | |
| Prefill 8k / 32k | – | 3k prompt: 291.2 (3.0) / 330.3 (2.5) (b16b) | 359.5 / 329.8 (b12) | 371.7 / 341.3 (b13) | 497–616 / 455–564 practical |
| Prefill near window | – | – | 298.6 at 60.7k (b12) | 334.8 at 37.7k (b13) | |
| Needles ~50% / ~95% | – | – | 3/3 at 32.8k / 3/3 at 61.8k (b12) | 3/3 at 20.4k / 3/3 at 38.2k (b13) | |
| codeeval (8 tasks) | – | – | 8/8 (b18) | 7/8 (b17) | |
| Card VRAM (incl. ~1 GB desktop) | – | 9.4 GB | 11.56 GB | 11.70 GB | |
| Ready (warm page cache) | – | 7–9 s | 1.9 s (b12) | 1.7 s (b17) | ~2 s |

## Profiles

| `VARIANT=` / `NQ_PROFILE=` | Window, K/V | Speculation | Decode d0 off / on | Decode deep | Prefill 8k / 32k / near window | Needles | Card VRAM | Run |
|---|---|---|---:|---:|---|---|---:|---|
| **2.5 / default** | 64k q4_0 | ngram-mod + 0.8B draft n 8 | **41.93 / 25.65** | 25.05 at 60k | 359.5 / 329.8 / 298.6 at 60.7k | 3/3 at 32.8k, 3/3 at 61.8k | 11,557 MiB | b12 |
| 2.5 / long | 112k q4_0 | ngram-mod | 22.96 / 23.79 | 11.61 at 105.7k | 370.9 / 341.3 / 272.7 at 105.7k | 3/3 at 57.4k, 3/3 at 108.1k | 11,703 MiB | b14, b15 |
| 3.0 / default (= long) | 40k q4_0 | ngram-mod | 21.90 / 22.73 | 16.38 at 37.7k | 371.7 / 341.3 / 334.8 at 37.7k | 3/3 at 20.4k, 3/3 at 38.2k | 11,699 MiB | b13 |
| 3.0 / fast | 8k q4_0 | ngram-mod + 0.8B draft n 8 | 38.98 / 27.50 | 34.50 at 7.5k | 359.3 at 8k | 3/3 at 4.0k, 3/3 at 7.1k | 11,699 MiB | b13 |

- **Rewriting text already in the context** (an agent returning an edited file): ngram-mod drafts whole spans and
  decode reaches 137–140 tok/s in every profile that has it (b03, b07, b11).
- **TTFT:** 22 s at 8k, 97 s at 32k, 208 s at 62k and 400 s at 108k (b12, b15): prefill is the slow part of long prompts.
- **Images:** add `NQ_MMPROJ=cpu` to any profile (b19). `NQ_MMPROJ=1` (projector on the GPU) fits only 2.5 bpw at 32k
  without the draft model.
- **Thinking on vs off:** the draft model helps much less with thinking on (+12% over ngram-only at 2.5 bpw, b07),
  because the 0.8B model predicts reasoning prose worse than code (acceptance 0.66–0.69 vs 0.80–0.85).

## What was tried

| Lever | Result | Verdict | Batch |
|---|---|---|---|
| ngram-mod speculation (drafts from text already in the context) | rewrite-a-file case 22.9 → 140.5 tok/s (accept 0.83); fresh code 23.1 → 23.0 | **kept in every profile**: free (no model, ~0.1 GB) | b03 |
| Qwen3.5-0.8B as a draft model (same tokenizer, own embedding and head) | fresh code 23.2 → 43.5 tok/s at n 8 | **kept where it fits** (costs ~0.6–1.0 GB of window) | b04 |
| ngram-mod + draft model together | keeps ngram's 138 tok/s on rewrites and the draft's gain on fresh text | **kept** | b04, b05 |
| Draft length n 4 / 6 / 8 / 12 / 16 | 37.8 / 35.2 / 44–45 / 40.3 / 29.9 tok/s (fresh code, thinking off) | **n 8** | b05, b07 |
| Draft p-min 0 / 0.6 / 0.75 / 0.9 | 37.8 / 41.3 / 44–45 / 39.1 off; 0.6 is +9% with thinking on but −7% off | **0.75** | b05, b07 |
| Q4_K_M requant of the draft (draft K/V q4_0) vs its Q8_0 | same speed (controls 39.3–41.6), −362 MiB | **Q4_K_M** | b11 |
| Kintsugi's DFlash2 drafter | refused by the fork: it would share the target's trellis-coded embedding and head | not possible | b03 |
| MTP | no MTP layer in either file | not possible | gguf |
| `-bs` backend sampling (the card's flag) | 23.12 vs controls 23.12 / 22.96 | rejected (noise) | b03 |
| Threads `-t 1 / 2 / 6` (the card uses `-t 1 -tb 16`) | 23.44 / 23.36 / 23.30 | inside noise: `-t 6` kept | b02 |
| K/V type, decode at 16k depth | f16 21.81, bf16 19.28, q8_0 20.22, q4_0 20.03 | bf16 (the card's) is the slowest here: the fork's BF16 flash-attention path is for SM90/SM120 | b02 |
| q4_0 K/V with the draft | 44.52 vs controls 39.3–41.6 | no cost at d0: q4_0 in every tuned profile | b11 |
| ubatch 256 / 512 / 1024 (prefill 8k) | 373 / 382 / does not allocate | **256**: the trellis compute buffer grows with ubatch (1,707 MiB at ub 512 for 3.0 bpw in llama-bench), so ub 512 buys +2% prefill with window; 3.0 bpw does not fit ub 512 at all | b02, b08 |
| The projector on the GPU vs the CPU | GPU: 2.5 bpw only, 32k without the draft; CPU: no VRAM cost | CPU (`NQ_MMPROJ=cpu`) for images | b08, b09, b19 |

## Quality

### KL divergence (b10, `tools/kld.sh`, 16 × 512 tokens, against the 3.0 bpw file with f16 K/V)

No BF16 or other higher-precision copy of Qwen3.8-27B is on disk, so nothing here measures NariQ's error against the
original model. It measures how far the 2.5 bpw file and each K/V type move away from the card's default file.

| Change | Mean KLD wiki | Mean KLD code | Same top token wiki / code | PPL ratio wiki / code |
|---|---:|---:|---:|---:|
| Run-to-run floor (3.0, f16 again) | 0.000000 | 0.000000 | 100.0 / 100.0% | 1.0003 / 1.0000 |
| 3.0, K/V bf16 | 0.000002 | 0.000005 | 99.90 / 99.98% | 1.0003 / 1.0001 |
| 3.0, K/V q8_0 | 0.000008 | 0.000029 | 99.80 / 99.90% | 1.0003 / 1.0000 |
| 3.0, K/V q4_0 | 0.001922 | 0.004879 | 98.11 / 98.48% | 1.0021 / 1.0049 |
| **2.5 bpw, K/V f16** | **0.165308** | **0.315863** | 84.17 / 86.18% | **1.0757 / 1.1617** |
| 2.5 bpw, K/V q8_0 | 0.165321 | 0.315870 | 84.24 / 86.13% | 1.0757 / 1.1616 |
| 2.5 bpw, K/V q4_0 | 0.166932 | 0.315930 | 83.65 / 86.15% | 1.0771 / 1.1649 |

- The 2.5 and 3.0 bpw files are far apart: different top token 14–16% of the time, perplexity 7.6% (wiki) and 16%
  (code) higher at 2.5 bpw. The card says both "match BF16" on its agent, math and vision benchmarks; on plain
  next-token prediction the 3.0 file is the better model, and which is closer to BF16 cannot be checked here.
- q8_0 and bf16 K/V sit at the floor. q4_0 K/V costs 0.002 / 0.005, 1/65–1/85 of the gap between the files.

### Coding, images, garbage

- **codeeval** (`../scripts/codeeval.py`: 8 tasks, temp 0, thinking on at effort medium, 8,000-token cap):
  2.5 default **8/8** (b18); 3.0 default **7/8** (b17: `lru` raised `NameError: name 'Node' is not defined`).
  Every answer stopped on its own. 8 tasks cannot tell these two apart.
- **Greedy prompts** (`tools/greedy.py`, 8 fixed prompts, 300-token cap, both files): coherent, a well-formed
  `<tool_call>`, correct arithmetic (403), no loops, no garbage (`runs/greedy/`, b17, b18).
- **NaN check:** every perplexity run in b10 finished with finite values on both files and every K/V type.
- **Image input:** 3/3 shapes and colours named on both files with the projector on the CPU, and on 2.5 bpw with it on
  the GPU (b19).

### The card's claims, checked where this card can

| Claim | Here |
|---|---|
| 3.0 and 2.5 bpw "match BF16" (DeepSWE, Terminal-Bench, AIME, MGSM, RealWorldQA) | not checkable: no BF16 on disk. The two files differ from each other by KLD 0.17 / 0.32 (b10) |
| Decode 88.9 (3.0) / 99.2 (2.5) tok/s at 4k on an RTX PRO 6000 | on the 3060: 21.9 / 23.0 plain, a 2.5/3.0 ratio of 1.05 vs the card's 1.12 |
| "Ampere … slower than comparable GGUFs for now" | decode is not slower: 3.0 bpw plain 21.9 tok/s vs 20.77 for a 10.4 GB IQ3_XXS finetune all on the GPU in `../qwen38-27b-family/` (its RESULTS.md, huihui row). Prefill is: 372 vs 534 tok/s at 8k |
| GeForce untested | works on the RTX 3060 (sm_86) with the fork's libtrellis |
| BF16 K/V | slowest K/V type on SM86 (19.28 vs f16 21.81 at 16k, b02): the fork's BF16 flash-attention path is for SM90 / SM120 |
| Card command `-c 131072` | does not start on 12 GB (b16) |

## Memory and startup

| Run | Card VRAM after the set | VmHWM | cgroup peak (counts page cache) | Ready |
|---|---:|---:|---:|---:|
| 2.5 default (b12) | 11,557 MiB | 10.7 GB | 10.3 GB | 1.9 s |
| 2.5 long (b14) | 11,679 MiB | 9.8 GB | 10.2 GB | 3.3 s |
| 3.0 default (b13) | 11,699 MiB | 10.3 GB | 18.4 GB (both files cached) | 14.8 s (first load of the 3.0 file) |
| 3.0 fast (b13) | 11,699 MiB | 10.3 GB | 18.7 GB | 2.0 s |
| stock 3.0 / 2.5 (b16) | 9,403 / 9,445 MiB | 10.8 / 9.1 GB | 2.2 GB | 9.0 / 6.7 s |

- VmHWM counts the mmap'd file pages read while loading (the weights are then copied to the GPU); afterwards the
  process keeps the TRL2 `token_embd` table (0.32 GB) in host memory, where the CPU decodes one row per token.
  `GPU_RUN_MEM=24G` leaves room for both files in the page cache.
- The working limit on this card is ~11.7 GB in use: loads above it failed or hit OOM on the first request (b06, b08).

## Not measured

- Error against the original BF16 model (no reference on disk: a BF16 GGUF is ~54 GB, a Q8_0 ~29 GB).
- Concurrency (every profile is `-np 1`).
- The 2.0 bpw file (not downloaded; the card calls it weaker).
- Answers longer than 8k tokens, and agent sessions of the card's kind (Claude Code at 262k): the window here is 112k at most.
- Full stock decode sets: the two `run.sh` runs were stopped early (b16b): 5 samples on 3.0 bpw (1.71–1.74 tok/s), 2 on 2.5 bpw (2.76–2.77).
