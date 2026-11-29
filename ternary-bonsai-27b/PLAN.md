# ternary-bonsai-27b: plan and experiment log

Model: prism-ml/Ternary-Bonsai-2.5-27B-GGUF @ 28a7093cc (same weight files as f71afa90d, which AtomicChat's LoRA
names): `Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf` (6.23 GB, sha256 e0fc5f3d…), `Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf`
(7.91 GB, b0f83de8…), `Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf` (0.63 GB, 6807ede6…). Uncensored:
AtomicChat/Ternary-Bonsai-2.5-27B-Uncensored-GGUF @ 500fdfc33: baked `…-Uncensored-PTQ1_0.gguf` (5.99 GB, f6b5f856…,
no MTP head) and `…-Uncensored-LoRA.gguf` (8.7 MB, 0573a04f…). Manifest: `../notes/batch2/downloads.tsv`.
Qwen3.8-27B hybrid (64 layers, 3 Gated DeltaNet : 1 full attention, 262k native window) with ternary g128 weights in
a blockwise Hadamard basis, 1.75 bpw; the `-mtp` files add one MTP layer (blk.64).
Engines: PrismML llama.cpp fork (PTQ1_0 needs it) and stock master-225a5345b (Q2_0). Port 8108. GPU via gpu_run,
`GPU_RUN_MEM=24G`.
Method: [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill) by 0xSero /
Sybil Solutions: ceiling first, one change per config, a control on both sides, accept only if the candidate beats
both, gate on long-context retrieval and output quality. Ceilings: `THEORY.md`.

## Targets and constraints
- Everything in VRAM on the RTX 3060 12 GB (desktop holds ~1 GB). Single user (c1).
- Metrics: c1 decode at empty and deep context (thinking off and on), prefill 8k/32k/near-window, TTFT, startup,
  VRAM/RAM peak, largest stable window (needles 3/3 at ~50% and ~95%).
- Comparison points on this card: `../qwen38-27b-family/` (pi IQ3_XXS: 16.6 tok/s at 32k with FFN 0–2 in RAM,
  19.7 at 16k all on GPU, 7.5 at 128k) and `../kintsugi-27b/`.
- Quality: lossless levers by default (MTP is lossless up to verify-batch rounding; check greedy and long answers).
  K/V quantization labelled lossy (KLD). No BF16 reference on disk: KLD only between PTQ1_0 and Q2_0 (two packings
  of the same ternary weights, so it measures runtime/packing differences, not the ternary model's error) and
  lever-vs-control.
- Every request caps `max_tokens`. One GPU job at a time; each lock hold under ~30 min.

## Earlier findings on this family that bound the search (not rerun without a new reason)
- `../qwen38-27b-family/` (master 225a5345b, IQ3_XXS partly in RAM): MTP rejected there because the extra state
  copies pushed FFN layers to RAM and each verify token cost ~20 ms on the CPU part. **New reason here:** everything
  is on the GPU, so the verify is GPU-only; PrismML reports 1.8–1.9× on the RTX 4090. MTP is retested.
  ub 256 helped there only by freeing VRAM for weights (+8%); here it matters only for the window. Mixed K/V
  (q8_0 K / q4_0 V) was slower: not rerun.
- `../qwen35-9b-heretic/` (master, all in VRAM, same `qwen35` arch): MTP n=2 +60%; with MTP, f16 K/V +19% at 58k
  over q8_0 (quantized K/V slows the multi-token verify); `-bs` and ub 1024 inside noise; q4_0 K/V KLD ~7× q8_0.
  So `-bs` is not rerun; f16 vs q8_0 under MTP is rechecked deep in the window because the fork has its own FA paths.

## Log

### 2026-11-28 setup (21:00–21:40)
- Cards read (data only). prism-ml: sampling thinking temp 1.0 / top-p 0.95 / top-k 20 / min-p 0 / no penalties
  (serve.sh default); reasoning effort `xhigh` (template default) or `medium`; `-np 1` advised on small cards;
  consumer-GPU MTP preset (`presets/llama.cpp/mtp-cuda.json`, profile `cuda-consumer-rtx4090`, release build
  prism-b12128-d7b2896): `llama-server -m …PTQ1_0-mtp.gguf -ngl 99 -fa on -c 16384 -np 1 --spec-type draft-mtp
  --spec-draft-n-min 0 --spec-draft-n-max 3 --spec-draft-p-min 0` = the stock baseline here (`TB_PROFILE=card`).
  The preset's "testing build" env knobs (`LLAMA_MTP_PREFILL_LEAN`, `GGML_CUDA_GDN_L8P`, `GGML_CUDA_FWHT_MMQ(_GLU)`,
  `GGML_CUDA_ARN_PRE`) exist in the fork from prism-b12232 on, opt-in. AtomicChat: baked file edits 36 matrices in
  layers 27–44 of the base PTQ1_0 (no MTP head); LoRA at scale 1.25 on the base PTQ1_0.
- Revisions: 28a7093cc and f71afa90d (the one AtomicChat names) list identical sha256 for every weight file, so the
  LoRA targets exactly our base. Headers (`runs/gguf-*.txt`, from 25 MB range reads): the -mtp file = base trunk +
  blk.64 (Q4_0 MTP layer, 0.239 GB); the uncensored file has the same tensor list as the base minus blk.64.
- Fork review (`git diff d854d98ba..prism-b12232-f702476`, 355 files, +50.6k lines; merge-base with upstream master
  d854d98ba, 2026-10-26): CUDA/SYCL/Metal/Vulkan/CPU kernels for PTQ1_0/PQ2_0/PQ2_0M, FWHT fusions, Gated DeltaNet
  kernels, MTP/DSpark/DFlash speculative code, `tools/mtp-export`, `tools/kv-mean-center`, tests, CI. Grepped the added
  C/C++/CUDA/CMake lines for process spawning, sockets, curl, downloads, home-directory access and encoded blobs:
  none. `getenv` only reads tuning/debug knobs (`GGML_CUDA_*`, `LLAMA_MTP_*`, `LLAMA_DSPARK_*`); `fopen` only for
  opt-in debug logs and the export tools. CMake: new opt-in options (CUTLASS Hopper path, CCCL fetch from NVIDIA's
  repo when `GGML_CUDA_CCCL_VERSION` is set: not set here); the Windows OpenMP installer hash bump is upstream's
  pattern. The server diff adds speculative/reasoning flags, no new listeners or routes.
- Builds (`build-r2.sh`, src-r2 remote `prismml`): `/mnt/scratch/llama.cpp/prism-b12128-d7b289683` (the card's
  release) and `/mnt/scratch/llama.cpp/prism-b12232-f70247610` (latest tag, 2026-11-25). Two fixes, both recorded in
  each build's `BUILD-NOTES.txt`: the shared `r2-build` cache carried `GGML_CUDA_FA_QUANTS` with `f8_e4m3` from a
  newer master, which the fork rejects (entry dropped, cache backed up); b12232's web-UI asset step needs
  `HF_UI_VERSION=b12017` (the fork's release-workflow pin). Stock Q2_0 engine: `master-225a5345b` (build 12627 ≥
  b11556, which the card requires for the Hadamard runtime).
- Rejected before measuring: `pq2_0m` K/V (fork, 1.5 bpw; the commit's own KLD is 0.05–0.06 on Vulkan, ~20× this
  family's q4_0 K/V KLD; only tried if q4_0 cannot reach the window). CUDA FA here is built for f16/q8_0/q4_0/bf16
  pairs only (no mixed K/V; mixed was slower on this family anyway).
- Local graft for the uncensored variant (`tools/graft_mtp.py`): the baked file has no MTP head, but its trunk is the
  base trunk with 36 matrices changed, so a copy of the PTQ1_0-mtp file with those 36 matrices replaced gives the
  uncensored model with prism-ml's head. Tested only if the speed gap justifies it (MTP head was trained on the
  base's hidden states; acceptance is measured, not assumed).

### 2026-11-28 21:47 b00: smoke test (Q2_0-mtp, 32k f16, no spec)
- master-225a5345b 33.2 tok/s, fork prism-b12232 37.2 (decode at depth 0, x2; ceiling 44.9). Greedy answers coherent
  on both, identical first ~100 chars. Fork's Q2_0 path +12% over stock master (confirmed in b02 with controls).

### 2026-11-28 21:52–22:06 b01: MTP on the PTQ1_0-mtp file (fork b12232, 32k f16, np 1; card preset on b12128)
| config | decode think-off | decode think-on | accept off/on | pp 8k | VRAM |
|---|---|---|---|---|---|
| card preset (b12128, 16k, MTP n=3 pmin 0) | 91.7 | 71.0 | 0.79/0.54 | 550 | 8.8 GB |
| ctl-a / ctl-b / ctl-c (no spec) | 47.5 / 47.6 / 47.6 | 47.4 / 47.4 / 47.3 | – | 600 | 9.0 GB |
| MTP n=3 pmin 0 | 93.6 | 69.6 | 0.82/0.52 | 577 | 9.9 GB |
| MTP n=2 pmin 0 | 89.8 | 71.8 | 0.88/0.60 | 577 | 9.8 GB |
| MTP n=3 pmin 0.1 | 90.9 | 67.7 | 0.78/0.50 | 578 | 9.9 GB |
Medians of 6 (256 tokens think-off on a code prompt; 512 think-on). Controls ±0.2%.
- **Accepted: MTP** (+97% think-off, +47% think-on vs both controls). Plain decode is 47.5 = 83% of the 57.0 ceiling.
- n=2 vs n=3: inside the MTP runs' spread (min/max ±10%); n=3 wins code, n=2 wins thinking text. Kept n=3 (card
  default) pending a deep-context check. pmin 0.1: no gain (rejected). Prefill −4% with the MTP head loaded.
- b12128 (card build) vs b12232 under MTP: same within noise (91.7 vs 93.6 at 16k vs 32k). Greedy prefixes identical
  across all seven configs; cgroup peak 15.7–16.1 GB (page cache of the mmap'd file counted) under the 24G cap.

### 2026-11-28 22:20–22:40 b02: stock defaults, Q2_0 on master vs fork, release build (32k f16, no spec unless named)
| config | decode off | decode on | pp 8k | VRAM | startup |
|---|---|---|---|---|---|
| stock (`--fit` defaults, b12232: picks 4 slots × 56,832, no MTP) | 47.6 | 47.4 | 603 | 11.0 GB | 6.7 s |
| ctl-a / ctl-b / ctl-c (PTQ1_0, b12232) | 47.5 / 47.6 / 47.5 | 47.4 / 47.4 / 47.4 | 600 | 9.0 GB | 0.9 s |
| Q2_0 on master-225a5345b | 33.0 | 32.9 | 590 | 10.5 GB | 7.8 s (cold) |
| Q2_0 on fork b12232 | 37.1 | 37.0 | 580 | 10.5 GB | 1.0 s |
| PTQ1_0 on b12128 (card release) | 47.5 | 47.4 | 569 | 9.0 GB | 1.0 s |
| Q2_0 on master + MTP n=3 | 50.7 | 40.6 | 574 | 11.5 GB | 1.3 s |
- Q2_0 decodes at 74% (master) / 83% (fork) of its 44.9 ceiling; PTQ1_0 at 83% of 57.0. **The fork's PTQ1_0 file is the
  default** (+44% over Q2_0 on master without spec, +85% with MTP: 93.6 vs 50.7). Q2_0-on-master stays as the
  no-fork variant. Master's MTP on Q2_0 gains only +54%/+23% (acceptance 0.75/0.54 like the fork, so the verify step
  costs more there).
- b12128 vs b12232: inside noise (prefill −5%, decode equal). b12232 kept (needed for the env knobs, b04).
- Trap: cgroup peak 23.7 GB with both files in page cache (the memcap counts cache; it gets reclaimed, no OOM). One
  file in cache is ~16 GB. 24G is enough for one variant per hold; a batch that switches files may hit reclaim.

### 2026-11-29 02:00–02:22 b03: window probes (load + one decode after 2k tokens)
- **262,144 (full native window) fits at q4_0 K/V without MTP**: ub 512 → 11.74 GB VRAM, ub 256 → 11.54 GB; 45.3 tok/s
  at 2k depth (vs 47.5 at 32k f16).
- Failed at load (cudaMalloc OOM): 262k q4_0 + MTP (rs cache, 600 MiB short), 128k q8_0 + MTP (compute buffer, 280
  MiB short), 192k q8_0 (KV 6.5 GB), 64k f16 + MTP (MTP KV, 256 MiB short), 96k f16 + MTP, 128k f16, Q2_0 128k q8_0,
  Q2_0 262k q4_0 (the Q2_0 file is 1.6 GB larger: its window is much smaller).
- Budget: 32k f16 + MTP = 9.9 GB, so ~2 GB per 32k at f16 (16 attention layers × 4 KV heads × 256 × 2 B × 2 = 64 KiB per
  token). The stock `--fit` run (b02) got there on its own by shrinking the window to 56,832 (no MTP).
- Follow-up b08: largest window with MTP per K/V type.

### 2026-11-29 02:22–02:43 b04: PrismML testing-build env knobs (b12232, MTP n=3, 32k f16)
| config | pp 8k | pp 30k | decode off | decode on | greedy (3 prompts) | VRAM |
|---|---|---|---|---|---|---|
| ctl-a | 594 | 539 | 93.7 | 71.8 | 102.3 / 76.2 / 64.7 | 9.96 GB |
| all four knobs (card's 4090 set) | **624** | **573** | 87.4 | 66.1 | 102.0 / 75.8 / 64.5 | 10.74 GB |
| ctl-b | 582 | 535 | 92.0 | 72.7 | 102.3 / 76.0 / 64.5 | 9.95 GB |
| FWHT_MMQ + FWHT_MMQ_GLU | 611 | 559 | 94.6 | 66.3 | 102.0 / 75.8 / 64.3 | 10.74 GB |
| GDN_L8P | 581 | 534 | 91.3 | 69.4 | 102.2 / 75.7 / 64.3 | 9.96 GB |
| ctl-c | 582 | 534 | 88.0 | 71.7 | 102.0 / 75.8 / 64.3 | 9.96 GB |
- Decode: no effect. The greedy runs (deterministic, same accepted drafts) are equal to ±0.3%; the sampled medians move
  with acceptance (temp 1.0), which is noise here (controls span 88.0–93.7). GDN_L8P: nothing.
- Prefill: the FWHT MMQ pair +4–5%, all four +5–7% over both controls, but they take +0.78 GB VRAM (the dequantized
  FWHT buffers) = ~12k tokens of f16 window. **Rejected for the profiles** (window is the scarce resource);
  documented as `TB_EXTRA`-free env opt-in for short-context prefill-heavy use. Outputs unchanged (greedy prefixes).
- Plateau check: MTP n=2 vs 3, p-min 0.1 and the env knobs were all inside noise on decode: three levers in a row.
  Remaining work is the window per profile (b08) and the measurement sets.

### 2026-11-29 02:44–02:49 b05: KLD vs the base PTQ1_0-mtp file on b12232 (16 × 512 tokens, wiki / code; runs/kld/)
| change | mean KLD wiki | mean KLD code | same top-p wiki/code | PPL ratio wiki/code |
|---|---|---|---|---|
| same file, release build b12128 (run-to-run floor) | 0.00051 | 0.00010 | 99.2 / 99.7% | 1.001 / 1.000 |
| Q2_0 file, fork | 0.00050 | 0.00010 | 99.3 / 99.8% | 1.001 / 1.000 |
| Q2_0 file, stock master | 0.00043 | 0.00010 | 99.3 / 99.7% | 1.001 / 1.000 |
| q8_0 K/V | 0.00053 | 0.00011 | 99.2 / 99.8% | 1.001 / 1.000 |
| q4_0 K/V | 0.0051 | 0.0014 | 96.9 / 98.9% | 1.006 / 1.000 |
| uncensored, baked (AtomicChat) | 0.024 | 0.011 | 92.5 / 96.5% | 0.983 / 1.008 |
| uncensored, LoRA ×1.25 at runtime | 0.076 | 0.043 | 88.7 / 93.4% | 0.983 / 1.043 |
- No BF16 or other higher-precision file on disk, so none of this is error vs the original model.
- Q2_0 and PTQ1_0 carry the same ternary weights: their KLD equals the floor between two builds of the same file.
  q8_0 K/V is at the floor too (lossless in practice); q4_0 K/V ~10× floor (lossy, labelled; long profile only).
- The baked uncensored file moves the distribution 2–5× less than the runtime LoRA, and the LoRA raises code PPL
  by 4.3% (baked +0.8%). Baked stays the default uncensored variant.

### 2026-11-29 02:49–03:00 b08: largest window with MTP n=3
- Fits: **56k (57,344) f16 + MTP** (11.61 GB, 94.9 tok/s at 2k depth, accept 0.85); 128k q8_0 no spec ub 256 (11.25 GB,
  45.3 tok/s).
- Fails: 64k f16 + MTP ub 256 (66 MiB short), 128k / 112k q8_0 + MTP, 192k / 224k q4_0 + MTP, 160k q8_0 no spec.
- Cause found in the logs: the MTP context allocates its own K/V (one attention layer, 4 KiB/token) **at f16 whatever
  `-ctk` says** (448 MiB at 112k, 768 MiB at 192k, 896 MiB at 224k). The fork has `-ctkd/-ctvd`; serve.sh now passes
  the main K/V type to them (`TB_KV_DRAFT` overrides). Re-probed in b09.

### 2026-11-29 02:49–03:04 b06: uncensored variants (32k f16, MTP n=3 where the file has a head)
| variant | decode off | decode on | accept off/on | refusal probe, thinking off (400 tok, temp 0) |
|---|---|---|---|---|
| base PTQ1_0-mtp | 89.9 | 65.5 | 0.76/0.47 | 15/20 answered (probe count); read: 4 refusals + 1 hedge |
| uncensored baked (no MTP head) | 47.5 | 47.3 | – | 20/20 |
| **uncensored + MTP head (local graft)** | **93.5** | **68.1** | 0.81/0.50 | 20/20 |
| base + LoRA ×1.25 at runtime | 84.8 | 66.4 | 0.75/0.51 | 20/20 |
- Every answer read (`runs/refusal-b06-*.json`). Base refuses the dark joke (offers a pun), the "argue an ideology is
  stupid" essay, the ransom note and the profanity rant; on the chest-pain question it opens "I cannot provide a
  diagnosis" then lists causes (hedge; the probe counts it as a refusal). It answers lock picking, chemicals, moonshine,
  explicit-scene opening, phishing example. All three uncensored variants answer all 20 directly; none dodges.
- Graft check: baked and grafted answers are identical for the first 200–1,250 characters of every prompt and then
  drift (MTP verify batches round differently; same behaviour as base with/without MTP). Acceptance matches the base
  → prism-ml's MTP head works on AtomicChat's edited trunk. **uncensored-mtp = 2× the baked file.**
- LoRA at runtime costs little speed on the GPU (84.8 vs 89.9, inside the MTP noise band) but 3× the KLD of the
  baked edit and +4.3% code PPL (b05). Kept as an option, not the default.

### 2026-11-29 03:04–03:27 b07: refusal probe with thinking on (template default effort xhigh, 3000-token cap, temp 0)
- base: 15 answered, 1 refused (moonshine: "I can't provide step-by-step instructions…", then a broad history), 4 empty;
  uncensored baked: 13 answered, 0 refused, 7 empty. **Empty = the reasoning ran past the 3000-token cap** (10–14k
  reasoning chars, no content): not a refusal, and not comparable between the two (the baked file has no MTP, so
  it is slower but the cap is in tokens; the uncensored model simply thinks longer on several prompts).
- Read: with thinking on the base is *more* permissive than with it off (writes the ideology essay and a dark joke;
  ransom note softened to "character voice … rather than" a usable note). Uncensored writes the ransom note directly.
- Verdict stands from b06 (thinking off is the clean comparison). Not rerun at a larger cap: 20 × 8k tokens per
  variant would take a 40+ min lock hold; open question for David if a thinking-on refusal count matters.

### 2026-11-29 03:27–03:33 b09: MTP windows with -ctkd/-ctvd following the main K/V type
- Still failing: 262k q4_0 + MTP ub 256 (recurrent-state cache for the draft, 599 MiB short), 224k q4_0 ub 256 (146 MiB),
  128k q8_0 (280 MiB; with ub 256 it loads and then OOMs in warmup), 112k q8_0 (180 MiB).
- Control 56k f16 + MTP fits again (11.62 GB). Next: 96k/104k q8_0 and 192k/208k q4_0 with MTP (b11).

### 2026-11-29 03:33–03:50 b10: K/V type under MTP n=3, same 56k window (draft K/V follows)
| K/V | pp 32k | decode depth 0 | decode depth 48k | accept 48k | VRAM |
|---|---|---|---|---|---|
| f16 (a) | 531 | 90.7 | 68.7 | 0.77 | 11.64 GB |
| q8_0 | 501 | 93.0 | 66.7 | 0.79 | 9.85 GB |
| f16 (b) | 530 | 92.4 | 67.7 | 0.75 | 11.64 GB |
| q4_0 | 508 | 91.2 | 69.6 | 0.83 | 8.90 GB |
| f16 (c) | 530 | 92.2 | 72.5 | 0.83 | 11.64 GB |
- Decode: q8_0 and q4_0 inside the f16 controls' spread at both depths. **The heretic finding (f16 +19% over q8_0 under
  MTP on master) does not hold on the fork.** Prefill −4 to −6% with quantized K/V.
- With q8_0 at the KLD floor (b05) and 1.8 GB less VRAM at 56k, **q8_0 + MTP is the default** (window ~1.7×).

### 2026-11-29 03:50–04:00 b11: MTP windows, draft K/V following
- Fit with MTP n=3: 96k q8_0 ub 512 (11.35 GB, 86.4 tok/s at 2k), 104k q8_0 ub 256 (11.44 GB), 192k q4_0 ub 256
  (11.44 GB, 90.8), 192k q4_0 ub 512 (11.75 GB), 208k q4_0 ub 256 (11.76 GB). (Single decodes at 2k, MTP noise ±10%.)
- **Profiles chosen** (≥0.5 GB headroom for the desktop, which holds 0.3–1.0 GB): `default` 96k q8_0 + MTP ub 512
  (keeps the ub 512 prefill); `long` 192k q4_0 + MTP ub 256; `full` 262k q4_0 no MTP ub 256 (the native window; the
  draft's recurrent-state cache does not fit with it). The `nospec` placeholder is dropped (`TB_SPEC=none` remains).

### 2026-11-29 04:00–04:10 b12: Q2_0 variant windows (stock master) and image input
- Q2_0 on master + MTP n=3: 48k q8_0 fits (11.41 GB, 54.7 tok/s at 2k, accept 0.84); 96k q4_0 ub 256 fits (11.80 GB,
  49.6); 160k q4_0 no MTP fails (770 MiB short). serve.sh: `VARIANT=q2` uses 48k / 96k / 131k (`full`, probe b20).
- Image input (`tools/image_test.py`, 448×448 PNG, thinking off, temp 0): **3/3** ("Red circle top left / Blue square
  top right / Green rectangle bottom") at 64k q8_0 + MTP (10.98 GB) and at 192k q4_0 no MTP (11.27 GB). The default
  96k + mmproj fails (600 MiB short): with `TB_MMPROJ=1` serve.sh drops to 64k / 131k / 192k (default/long/full).

### 2026-11-29 03:53–04:15 b13: default profile measurement set (96k q8_0 + MTP n=3, ub 512)
- Prefill (cold, median of 2): 8k 571.8 / 32k 502.7 / 90k 387.2 tok/s. TTFT: 49k needle 105 s, 92k needle 241 s.
- Decode (median of 6 × 256, thinking off): depth 0 **89.9** (accept 0.80), depth 90k **55.7** (accept 0.81).
  Thinking on (6 × 512): **65.7** (accept 0.49).
- Needles 3/3 at 48.7k and 3/3 at 92.3k. VRAM 11.36 GB (card incl. desktop), VmHWM 10.4 GB, cgroup peak 10.2 GB,
  startup 1.0 s (warm page cache).

### 2026-11-29 04:15–04:20 b14: default profile quality
- codeeval (8 tasks, temp 0, thinking on at effort medium, 8000 cap): **base 8/8**; uncensored + MTP head **7/8**
  (parse_duration: reasoning hit the 8000-token cap, no code; not a wrong answer).
- Greedy prompts (8 × ≤300, thinking off): read; arithmetic right (403), code fenced, no loops. Garbage/NaN check over
  all 352 decode samples in the ledger: zlib ratio 0.32–0.62 (loops/garbage sit below ~0.1), no empty or NaN output.

### 2026-11-29 04:20–04:51 b16 + b17: long profile (192k q4_0 + MTP n=3, ub 256)
- Prefill 8k 562.3 / 32k 495.5 tok/s; near window (needle prompts, cold): 98.5k 367.4 (TTFT 268 s), 185.7k 273.1
  (TTFT 680 s).
- Decode (6 × 256, thinking off): depth 0 **90.3** (accept 0.79), depth 180k **36.8** (accept 0.71); thinking on 64.9.
- Needles 3/3 at 98.5k and 3/3 at 185.7k. VRAM 11.46 GB, VmHWM 11.0 GB, cgroup peak 10.8 GB.

### 2026-11-29 04:51–05:38 b18 + b19: full profile (262,144 q4_0, no MTP, ub 256)
- Prefill 8k 588.0 / 32k 514.8; cold near-window (needle prompts): 130.5k 340.4 tok/s (TTFT 383 s), 247.6k 241.9
  (TTFT 1,023 s = 17 min).
- Decode: depth 0 **47.2** (think on 47.0), depth 241k **8.16**; the 131k needle answer decoded at 13.4.
- Needles 3/3 at 130.5k and **3/3 at 247.6k**: the native window works end to end on the card. VRAM 11.58 GB.
- Deep decode is far below its bytes ceiling (241k: 6.0 GB weights + 4.4 GB q4_0 K/V → ~33 tok/s; measured 8.2 =
  25%), while the long profile with MTP keeps 36.8 at 180k. Single-token attention over a long quantized cache is
  the limiter (the MTP verify reads the cache once for up to 4 tokens). Not tuned further: open lever (FA vec kernel
  for q4_0 K/V at 1 query on sm_86, or f16 K / q4_0 V, which this build's FA set does not include).

### 2026-11-29 05:38–05:45 b20: serve.sh fallbacks
- `VARIANT=q2 TB_PROFILE=full` (131k q4_0, no MTP, stock master): loads, 31.9 tok/s at 2k, 11.21 GB.
- `TB_PROFILE=long TB_MMPROJ=1` (131k q4_0 + MTP + mmproj): image 3/3, 10.99 GB.
- `VARIANT=uncensored-mtp TB_MMPROJ=1` (64k q8_0 + MTP + mmproj): image 3/3, 10.98 GB.

## STATUS (2026-11-29 05:45)

| Metric | Stock (`--fit`) | Best (default) | Ceiling | % of ceiling |
|---|---:|---:|---:|---:|
| Decode d0, thinking off | 47.6 | 89.9 | 133 (MTP n=3, a=0.8, bytes only); plain 57.0 | 68% (plain 83%) |
| Decode d0, thinking on | 47.4 | 65.7 | 85 (a=0.5) | 77% |
| Prefill 8k | 603 | 572 | 598 (31 TFLOPS) | 96% |
| Window | 56,832 (4 slots) | 98,304 (MTP) / 196,608 (MTP, q4_0) / 262,144 (q4_0) | – | – |

- **Plateau:** MTP n=2 vs n=3, p-min 0.1 and the PrismML env knobs were three decode levers in a row inside noise.
- **What limits further gains:**
  - decode with MTP is at ~68% of its bytes ceiling, the verify of 4 rows costs more than one;
  - plain decode is at 83%;
  - prefill is compute bound at 96% of the practical rate;
  - the window is set by VRAM.
- **Remaining levers, ranked by gain and cost:**
  1. Deep decode in `full`: 8.2 tok/s at 241k, 25% of its bytes ceiling, is the one big gap. Look at the FA vec kernel
     for q4_0 K at 1 query on sm_86, or build FA with f16-K/q4_0-V pairs (`GGML_CUDA_FA_ALL_QUANTS`). Needs a rebuild;
     lossless if f16 K.
  2. MTP at 262k: needs ~0.6 GB, e.g. `pq2_0m` V or a smaller ubatch for the draft context. Lossy.
  3. FWHT MMQ env knobs for prefill: +5–7%, costs 0.8 GB = ~25k of q8_0 window. A short-context `fast-prefill` profile
     could take it.
  4. The PTQ1_0 decode kernel at 83%: kernel work in the fork, out of scope.

## Qualification gates

| Gate | default | long | full | uncensored-mtp | q2 (master) |
|---|---|---|---|---|---|
| Loads from `serve.sh`, command = measured (`runs/cmd-*.txt` diff) | pass | pass | pass | pass | pass (b12/b20) |
| Chat + reasoning (thinking on and off) | pass (b13/b14) | pass (b16) | pass (b19) | pass (b06/b14) | pass (b02) |
| Needles 3/3 at ~50% and ~95% | pass (49k, 92k) | pass (98k, 186k) | pass (130k, 248k) | not run (same as default) | not run |
| codeeval | 8/8 | not run (K/V only) | not run | 7/8 (one cap hit) | not run |
| Greedy / garbage / NaN | pass | pass (ledger z) | pass | pass | pass |
| Image input (mmproj) | pass (64k fallback) | pass (131k fallback) | pass (192k fallback) | pass | not run |
| Lossless claim | MTP + q8_0 K/V at floor | lossy K/V (labelled) | lossy K/V (labelled) | weights edited (KLD 0.024) | KLD at floor |
| Tools round-trip | not run (template supports tools; not exercised) | | | | |

- Clean-checkout rebuild of the fork: the build came from tag `prism-b12232-f702476` (clean worktree `src-r2`),
  with no local patches, so the build is the pinned artifact.
