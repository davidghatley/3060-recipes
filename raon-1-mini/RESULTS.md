# Raon-1-mini results

- GPU: RTX 3060 12 GB (sm_86), ~1 GB of it held by the desktop. CPU: i5-12500, 6 threads. RAM: 62 GiB. Measured
  bandwidth: 342 GB/s VRAM (`runs/gpubw.txt`), 57.1 GB/s RAM at 6 threads on a quiet host (56.8 re-measured here at load 4, `runs/membw.txt`; `THEORY.md`).
- Model: KRAFTON/Raon-1-mini (30B-A4B MoE; 25 layers: 18 Raon Delta Attention + 7 gated MLA, layer 0 dense, 24 MoE
  layers with 128 routed experts top-6 plus a shared expert; 4 mHC residual streams; vocabulary 259,840; 262k window).
- Weights: KRAFTON/Raon-1-mini-gguf @ 5369b6d7 (gated), `raon-1-mini-Q4_K_M.gguf` (sha256 38e9910c…, 19.7 GB: routed
  experts Q4_K gate/up with Q8_0 or Q5_0 down, 17.11 GB; LM head Q6_K; `runs/gguf-info-model.txt`) and the DFlash2
  drafter `dflash-raon-1-mini-Q8_0.gguf` (sha256 7ddb4223…, 0.73 GB, 5 layers, block 8; `runs/gguf-info-dflash.txt`).
- Runtime: `/mnt/scratch/llama.cpp/krafton-raon-b5547cce7` = krafton-ai/llama.cpp branch `raon-1-mini` at **b5547cce7**
  (merge-base with ggml-org master 412a363c6), CUDA build by `tools/build.sh` (`runs/build-krafton.log`).
- Measured 2026-11-29. Speed rows: `tools/srvtest.py` (llama-server's own timings; decode = median of 6 capped coding
  answers with thinking off, prefill = median of 2 cold prompts), driven by `tools/gate.sh`, each tuning candidate
  between controls in one GPU-lock hold. Raw: `runs/ledger.jsonl`, `runs/batches/*.log`, `runs/server-*.log`,
  `runs/bench/`. The GPU queue was shared with two other recipe sessions; host load and compiler count are logged at
  the start and end of every run.

## Verdict

- **Ships: `serve.sh` default. Every routed expert in RAM, a 4900 MiB MoE cache of hot experts on the card, q8_0 KV,
  KRAFTON's DFlash2 drafter with 3 draft tokens, ubatch 1024, `--load-mode none`, the full 262k window. 62.7 tok/s decode at empty context, 34.6 at 128k and 24.5 at 245k; prefill 820 tok/s at 8k, 655 at 32k, 353 at 131k and 228 at 247k. Needles 3/3 exact at 131k and 247k, codeeval 8/8, no loops. Against stock `--fit`: 1.43× decode, 1.65× prefill.**
- **The card's `llama-server` line loads on 12 GB** (`--fit` picks the split, 10.91 GB on the card) and decodes at
  41.6 tok/s, prefill 492.8. Stock flags without the card's sampler and `--reasoning on` give 44.0 / 497.0; that is
  the baseline.
- **The MoE cache beats the static split.** Every expert in RAM plus a 5000 MiB cache gives 51.1 tok/s against 43.9 / 43.8 stock controls (+16%), and `--load-mode none` with ub 1024 gives +85% prefill. A 3000 MiB cache is 6% slower than stock (PLAN 2b, 3).
- **q8_0 KV frees cache room** (5900 MiB instead of 5000): 54.8 against 51.4 / 50.8 at empty context, but 24.4
  against 26.7 for f16 at 128k without the drafter. The attention path, not the KV bytes, sets the cost at depth (THEORY.md).
- **The card's drafter setting (n 7) is 38% slower** than no drafter with experts in RAM (31.8 tok/s, acceptance
  0.44): each 8-token verify batch reads the union of every token's experts from RAM.
- **Three draft tokens win**, but only with q8_0 KV (the cache can stay at 4900 MiB next to the drafter): 62.7 against 54.7 / 55.2 no-drafter controls (+14%, repeated), and **34.6 against 24.4 at 128k (+42%)**, where a 4-token verify batch shares one pass over the attention cache. With f16 KV and a 4000 MiB cache the drafter was noise at empty context.
- **The whole window holds up.** Needles 3/3 exact at 130.6k and 247.4k. Only 7 of 25 layers keep a KV cache (576
  values per token), so 262k at q8_0 is 1.1 GB.
- **A prompt near the top of the window takes about 18 minutes to the first token** (247.4k tokens at 227.8 tok/s).
  Prefill is attention-bound at depth.

## Baseline vs tuned vs ceiling (single user, 262k window)

| Metric | Card line | Baseline: stock `--fit`, f16 KV, ub 512, mmap | **Tuned (`serve.sh` default)** | Practical ceiling | Bandwidth ceiling |
|---|---:|---:|---:|---:|---:|
| Decode, empty context | 41.6 (41.2–41.7) | 44.0 (43.0–44.0) | **62.7** (48.5–64.3), **1.43×** | 81.8 | 114 |
| Decode at 128k | not measured | 24.7 (24.6–24.9) | **34.6** (25.4–37.4), **1.40×** | | |
| Decode at 245k | | not measured | **24.5** (20.6–26.5) | | |
| Prefill 8k (TTFT) | 492.8 (16.1–16.4 s) | 497.0 (15.9–16.3 s) | **820.0 (9.8 s), 1.65×** | | |
| Prefill 32k (TTFT) | | not measured | **655.3 (48.8–49.1 s)** | | |
| Prefill 130.6k / 247.4k (TTFT) | | 296.7 at 127.9k (431 s) / not measured | **353.4 (369 s) / 227.8 (1,086 s)** | | |
| Needles 130.6k / 247.4k | | not run | **3/3 / 3/3** | | |
| VRAM, card total (MiB) | 10,911 | 10,935–10,957 | 11,659–11,789 | 12,288 card, ~1,000 desktop | |
| RSS / cgroup peak with page cache (MiB) | 20,199 / 20,664 | 20,559 / 21,123 | 19,502–20,346 / 19,914–37,899 | 44G cap | |
| Ready after launch | 38 s (cold file) | 6 s (warm) | 8–18 s (warm) | | |

- Baseline and card line: `runs/batches/b00-baseline.log` (`m00-card-line`, `m01-stock-fit`); stock at 128k: `runs/batches/b13-qual-stock-code.log` (`d01-stock-128k`).
- Tuned: empty-context decode and 8k prefill from `runs/batches/b08-spec-repeat.log` (`m08-r2`), 128k from
  `b08` (`d08-q8-dflash-128k`); everything else from the qualification batches b11–b12 (`q08-*`). Five more runs of
  the same default on a busier host (load 7–12) read 58.5–61.2 (`m08-ctl-a..e`, `runs/batches/b09-spec-tune.log`, `b10-greedy-repeat.log`), and 58.5 in qualification (`q08-pp32k`).
- The practical ceiling is the measured line (12.23 ms fixed + 0.590 ms per layer whose experts are read from RAM)
  with every expert in VRAM, which does not fit; with every expert in RAM and no cache it is 37.9. The bandwidth
  ceiling counts bytes only (THEORY.md). The tuned default reaches 77% of the practical ceiling and 55% of the
  bandwidth ceiling; the drafter is what takes it past the 55 tok/s of the best undrafted config. The baseline is at 54% / 39%.

## What was tried

See PLAN.md for the full log with timestamps and controls.

| # | Change (from the row it names) | Decode / prefill 8k | Verdict |
|---|---|---:|---|
| 0 | the GGUF card's `llama-server` line | 41.6 / 492.8 | card baseline |
| 1 | stock: `--fit` split, f16 KV, ub 512, presence 0 | 44.0 / 497.0 | baseline |
| — | llama-bench, decode vs RAM layers | 37.86 → 46.03 for 24 → 16 RAM layers | the 0.590 ms/layer line |
| 2b | every expert in RAM + MoE cache 3000 MiB, f16, ub 1024, load-mode none | 41.2 / 870.7 | −6% decode |
| 3 | cache 5000 MiB | 51.1 / 917.0 | **accepted: +16% / +85%** |
| — | llama-bench at depth, f16 vs q8_0 KV | 36.39 vs 34.84 at 32k, 24.05 vs 21.64 at 131k | attention-bound at depth |
| 4 | q8_0 KV + cache 5900 | 54.8 / 937.7 | +7% at empty context |
| 3/4 deep | 3 vs 4 at 128k | 26.7 vs 24.4 | f16 +9% at depth without the drafter |
| 5 | DFlash2 n 7 (card), cache 4000 | CUDA OOM at load | drafter ubatch capped at 128 |
| 5b | DFlash2 n 7, cache 3000 | 31.8 / 800.4 | **rejected (−38%)** |
| 6 | DFlash2 n 3, f16, cache 4000 | 52.3 / 803.7 | noise |
| 7 | 4 + DFlash2 n 2, cache 4900 | 59.4 / 819.9 | superseded by 8 |
| 8 | 4 + DFlash2 n 3, cache 4900 | 60.9, repeat **62.7** / 820 | **accepted: default** |
| 8 deep | 8 at 128k | **34.6** (d04: 24.4) | +42% at depth |
| 9 | `-bs` on 4 | 55.2 / 877.4 | rejected |
| 10 | ub 2048, cache 4200 (f16, no drafter) | 47.1 / 1185.5 (32k: 897.0) | trade, kept as `RA_PROFILE=prompt` |
| 11 | ub 512, cache 5400 | 53.4 / 629.0 | rejected (−31% prefill) |
| 12 | f16 + DFlash2 n 3 + cache 4000 at 128k | 33.2 | loses to 8 at depth and at empty context |
| 13 | DFlash2 n 4 | 59.2 | noise |
| 14 | greedy draft sampling | 62.8, repeats 61.0 / 56.7 | noise (controls 58.5–61.2) |
| 15 | cache 5200 with the drafter | CUDA OOM at load | 4900 is the largest |
| 16 | presence penalty 1.5 (the card's chat setting) | 54.3 | a sampling choice; `RA_PRESENCE=1.5` |

Not tried (reasons in PLAN STATUS): thread counts (6 already won on this CPU in flint and inkling-2-mini),
`--no-op-offload`, a shorter window with a bigger cache (the whole window costs 1.1 GB at q8_0 and holds up),
concurrency, and kernel work on the 12.23 ms fixed part.

## Quality

### Quant drift

**Not measured.** No higher-precision reference fits: a Q8_0 file of a 30B model is ~32 GB and BF16 ~60 GB, and
`/mnt/models` has ~20 GB free. KRAFTON's card says the GGUF files were converted from the BF16 weights and Q6_K and
smaller were quantized with an importance matrix. Whether q8_0 KV changes output quality was not measured
either; only speed and needles were compared.

### Coding, long context, garbage

`scripts/codeeval.py` (8 Python tasks, temperature 0), every needle answer read. Raw: `runs/codeeval-*.json`, `runs/ledger.jsonl`.

| Gate | Result |
|---|---|
| codeeval, thinking off (`reasoning_effort: none`, `q08-code-nothink`) | **8/8**, 138–1,095 tokens per answer |
| codeeval, thinking on (effort low, 8192-token cap, `q08-code-think`) | **7/8** (`topo` fails an assert), 138–322 tokens per answer: effort `low` writes shorter answers than thinking off, so little reasoning is spent |
| needles, 130.6k (50% of the window) | **3/3 exact**, in order |
| needles, 247.4k (94%) | **3/3 exact**, in order |
| loops / garbage | none: loop score ≤ 0.04 on every speed answer, no empty answers, no NaN |

The drafter does not change the output distribution: the target model samples and verifies every token (both draft
samplings are lossless), so the quality gates ran on the default with the drafter on.

## Memory and startup

- VRAM: 11,659–11,670 MiB at load, up to 11,789 MiB after prompts (card total 12,288 MiB, ~1,000 of it the desktop's). The drafter
  and its compute buffers take what a 5200 MiB cache would need: 4900 MiB is the largest cache that loads.
- RAM: RSS 19,502–20,346 MiB on every run of the default. The gpu_run cgroup peaked at 19,914–37,899 MiB with page
  cache, under the 44G `GPU_RUN_MEM`. With a 20 GB cap the page cache would bind (the effect was not measured).
- Startup: ready 8–18 s after launch with the file in the page cache (`ready after` lines in `runs/batches/*.log`);
  38 s on the first cold read of the 19.7 GB file from `/mnt/models`.
- Time to first token: 9.8 s at 8k, 49 s at 32k, 6.2 min at 131k, 18 min at 247k. The prefix cache makes follow-up
  turns on the same context cheap: in the 245k decode run each follow-up re-read only its last ~1,030 tokens (8 s).

## Unverified

- Quant drift (above), and whether thinking-on answers carry real reasoning at each effort level: only effort `low`
  and `none` were run. The speed gate with thinking on (`q08-think`, 59.4 tok/s) produced answers of 152–640 tokens.
- Tool calls, Korean quality (the model's focus), concurrency (one slot only), the refusal profile.
- `RA_PROFILE=nospec` and `prompt` were measured in tuning only (no needles, no codeeval; `prompt` not at depth).
- Prefill on the default profile is 13% lower than without the drafter at 8k (820 vs 938); the drafter's prefill
  cost at depth was not measured separately.
