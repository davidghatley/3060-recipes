# nemotron-labs-image: plan and experiment log

Model: nvidia/Nemotron-Labs-Image-30B-A3B @ d7c2ba6a5 (autoregressive text-to-image; NemotronHForCausalLM, 52 layers:
23 Mamba-2, 23 MoE with 128 routed experts top-6 + 1 shared, 6 attention; vocab 327,680 of which 196,560 are visual
codebook tokens) plus its Nemotron-Labs-Image-Tokenizer (L24SQ ViT decoder, 16×16 patches, Leech-lattice codebook).
Weights: AtomicChat/Nemotron-Labs-Image-30B-A3B-GGUF @ f0d9baa3e, `Q4_K_M` (25.44 GB, sha256 3ff36f96…; by the card
74% of its parameters are really Q5_0, 6.23 bpw effective). Decoder: NVIDIA's `model.safetensors` (2.57 GB, sha256
1d94c3f7…) and its code from the same NVIDIA revision.
Engine: llama.cpp b671865c7 (AtomicChat's tested revision, stock, no runtime patch: their patch only changes the
converter). Port 8107. GPU through gpu_run, `GPU_RUN_MEM=44G` (experts in RAM).
Method: [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill): ceiling first,
one change per config, a control on both sides, accept only if the candidate beats both, gate on output.

## STATUS (2026-11-29 13:30, tuning stopped, qualification done)

Best: config 09 = `serve.sh` default (every routed expert in RAM, MoE cache 7000 MiB, cpu-share 0.95, `-bs`, f16 KV,
ub 512, 6 threads, -c 6144 -np 1). `generate.sh` wraps it with NVIDIA's tokenizer and decoder in one lock hold.

| Metric | Baseline (stock `--fit`, 01) | **Best (09)** | Practical ceiling | Bandwidth ceiling |
|---|---:|---:|---:|---:|
| Decode, full 1024² image | 38.70 (q10-stock) | **68.69** (q09-tuned, median of 8) | ~76.8 (the capped sample's rate; lower rows hit less) | 87 at 85 % hits; 109 all on the GPU (does not fit) |
| Wall per 1024² image | 108.6 s | **61.5 s** + 0.23 s decode | — | 48 s / 38 s |
| Capped sample | 38.38 / 38.62 | 75.39 / 76.83 | | |

Why it stops here:
- Plateau: the last two accepted gains were +2.0 % and +1.4 % (cache 7000), and cache 7500 gave +0.2 %. Threads,
  ub, cpu-share and load-mode none gave nothing or near-cap costs.
- The step is 14.6 ms against an 11.5 ms bandwidth floor at 85 % hits. The gap is the per-layer cost of 23 MoE + 23
  Mamba layers and the CPU-side misses. Kernel work, not flags.

Gates: 8/8 + 2/2 valid images, all looked at (RESULTS.md Quality). Determinism holds for the same config on a fresh
server, with one unexplained exception (13:05). Tuned ≠ stock at the same seed (divergence at token 15). Drift vs
BF16 not measured.

Remaining levers, ranked by expected gain per cost:
1. `-np 4` batch profile for several seeds at once (127 tok/s aggregate on capped samples, 1.65×). Needs a
   full-image qualification run and a parallel client in `generate.sh`.
2. Cache hit-rate logging (`LLAMA_MOE_CACHE_TRACE`) to replace the size curve with a measured hit rate. Diagnostic.
3. A smaller quant (Q4_0, ~18.8 GB) would raise the share of experts that fit in the cache. Disk is tight (20 GB
   free on /mnt/models), and quality would need a check. Not downloaded: no measured reason yet.
4. Requantizing the Q8_0 LM head (893 MiB, read every token) to Q5/Q4 would save ~0.9 GB/token of VRAM reads
   (~2.6 ms at 342 GB/s, up to +15 %). It is lossy over a 196k-code vocabulary and needs a check. It also needs a
   second 24 GB copy of the GGUF, which does not fit in the 20 GB free on /mnt/models (owner decision).

## Targets and constraints (from the brief, 2026-11-28)
- Fastest good-quality image generation on the 3060 + RAM: wall seconds per image at the card's recommended
  resolutions (1024×1024, 1184×880, 1248×832, 880×1184; all ~4,060–4,096 visual tokens) and a small one.
- Metrics: visual-token decode tok/s, wall s per image, prefill/TTFT, decoder time and VRAM (GPU vs CPU, after the
  generator frees VRAM or alongside it), startup, VRAM and RAM peak, % of the bandwidth ceiling.
- Quality: the card's sampling (temperature 0.9, top-p 1.0, top-k off, n_predict 4352) is quality-relevant and stays
  fixed unless a change is labelled. Fixed 8-prompt set (`prompts/set.json`), images saved with prompt and seed,
  determinism at a fixed seed, tuned vs stock at the same seed.
- Memory: 12 GB card (~1 GB held by the desktop), RAM job cap 44G (counts page cache).
- Window: 6,144 tokens is all an image needs (prompt ~80 + 4,176 generated).

## Speed protocol
- Hill-climb sample (from b03 on): a 400-token warm-up request, then `apples@1024x1024` capped at 1,200 generated
  tokens (the top ~18 rows of the image) for seeds 1–6; median of the six `predicted_per_second` values from
  llama-server's own timings. Same seeds in every config, so the workload is identical as long as the logits are.
  (Planned first as full 512×512 images; b01 showed the model does not produce valid 512×512 grids, see below.)
- Control / candidate / control in one gpu_run hold; accept only if the candidate beats both controls.
- Final numbers at 1024×1024 and 1248×832 (full images, decoded and inspected).

## Log
- **2026-11-28 21:05** Read both cards in full. AtomicChat's patch (`patches/nemotron-unitron.patch`) only touches
  `conversion/nemotron.py` (exports the 196,563 virtual visual/framing tokens as USER_DEFINED vocab entries); no runtime
  change, so stock llama.cpp at their tested revision b671865c7 runs the file. Built it as
  `/mnt/scratch/llama.cpp/master-b671865c7` (`build-r2.sh master=nli-b671865`, branch `nli-b671865` in `src-r2`).
  Read NVIDIA's `tokenization_unitron_lazy_vision.py` (pure tokenizer wrapper; "virtual" manifest mode writes nothing)
  and `modeling_l24sq_vit.py` (pure torch, optional flash_attn import, no I/O) before running them. Decoder env
  `/mnt/scratch/envs/nemotron-image` (torch 2.11.0+cu128, transformers 5.23.0, as AtomicChat tested; freeze in
  `runs/env-nemotron-image-freeze.txt`). NVIDIA small files verified against the pinned tree (git blob sha1).
- **21:40 d00** Decoder on CPU, fp32, 1024² (encode→decode of AtomicChat's example PNG): decode 29–31 s while a CUDA
  build was running; PSNR of the round trip 36.0 dB (codec works).
- **21:35 b01 s00 (config 00, card line)** `-ngl 99 -c 6144 -np 1` **does not load**: llama.cpp's fit aborts
  ("n_gpu_layers already set by user") and the CUDA buffer of 23,676 MiB fails to allocate.
- **21:36 b01 s01 (config 01, stock --fit)** loads in 9 s (warm page cache). 512×512 apples, seeds 1–6: decode
  37.0–38.2 tok/s, but **0/6 valid images**: the model samples a wrong size header (`height=512 width=5124`,
  `width=1144`) and then rows of ~72 or ~145 codes; three runs hit the 4,352-token cap with no `<|img_end|>`. 512×512
  is not one of the card's sizes. Speed samples move to 1024×1024 (capped at 1,200 tokens, after a 400-token warm-up).
  The gate script was edited while this batch ran, so its end-of-run memory row is missing (my error; reran in b02).
- **21:49 b02 s02 (config 01)** fox@1024×1024 seeds 42 and 43: **both valid**, 4,176 tokens each (same count as
  AtomicChat's A100 run), 38.16 / 37.99 tok/s, **110.3 / 110.6 s wall** per image, TTFT 0.86 / 0.73 s. Server VRAM
  9,776 MiB, RSS high-water 24.7 GB, cgroup peak 17.6 GB. Decoded on the CPU (fp32): 18.0 / 10.1 s. Images look right
  (fox, snowy pines, dawn light); s43 adds two unasked signs with made-up CJK-like glyphs, s42 has stray orange marks
  on a trunk.
- **22:20 b03 (placement, control = stock --fit)** medians of 6 × 1,200-token samples (`tools/summ.py c03`):
  ctl-a 38.38 / **cpu-moe 32.31** / n-cpu-moe 36 **fails to load** (CUDA OOM on the 1,114 MiB pp compute buffer: 8
  fixed MoE layers + 2.4 GiB non-expert + buffer > 12 GB) / **cpu-moe + 6000 MiB MoE cache 65.68** (min 65.31, server
  VRAM 9,268 MiB) / ctl-b 38.62. The cache beats both controls by +70 %, 6/6 valid. Placement winner: every routed
  expert in RAM plus the MoE cache. Fixed-on-GPU placements are out (they also cost the compute-buffer headroom).
  Next: cache size (b04), then cpu-share, ubatch (smaller compute buffer = more cache), load-mode, threads, -bs.
- **2026-11-29 b04 retry** The first b04 queue (22:21) never ran: `--need 11300` is more than the 11,185 MiB usable while
  ComfyUI idles at 220 MiB, and gpu_run gave up after 4 h (`runs/batches/b04-gaveup-need11300.log`). Re-queued with
  `NL_NEED=11000`; the largest cache size drops from 7800 to 7500 MiB for the same reason.
  `--need 11000` also stalls: the idle ComfyUI keeps a 220 MiB CUDA context after /free, so 10,965 MiB is the real
  ceiling. Stopped my own waiting job and re-queued at `NL_NEED=10900`.
- **09:36 b04 (cache size, control = cache 6000)** ctl-a 65.85 / 7500 **65.96** (server VRAM 10,770) / ctl-b 65.95:
  7500 is within noise of 6000 (+0.2 %), so no gain past 6000. 4000 (30.7) and 7000 (35.5) are **void**: the host
  load average rose to 16 during those two runs (another agent's work; spreads 24–37 and 30–44 tok/s), while the
  controls ran at 1–7. `tools/run.sh` now waits for a quiet host (1-min load < QUIET_LOAD) before each server start.
  b05 reruns 4000/5000/7000; b06 cpu-share and load-mode; b07 -bs, -t 12, ub 256.
- **11:43 b05–b07 (control = cpu-moe + cache 6000, quiet-host guard on)**
  - b05 cache size: ctl 65.47 / **4000 61.64** / **5000 64.47** / **7000 67.22** / ctl 65.88. Rises to 6000, then
    flattens: 7000 +2 % here, 7500 +0.2 % in b04. Hit-rate is not logged at default verbosity; the curve is the evidence.
  - b06: ctl 65.98 / share 0.8 **63.52** / share 1.0 **42.74** (every miss on the CPU) / **load-mode none 66.90**
    (+1.4 %, TTFT 519 ms vs 729) / ctl 66.01. load-mode none also lifts the batch cgroup peak to 40.8 GB (anonymous
    copy + page cache) against the 44 GB cap: **rejected**, +1.4 % does not pay for running 3 GB under the cap.
  - b07: ctl 65.82 / **-bs (backend sampling) 74.37 (+13 %)** / -t 12 60.37 / ub 256 65.87 (no change; ub only
    affects the 84-token prompt) / ctl 65.78. **-bs accepted.**
  - ~~Token identity: identical across all configs~~ **Wrong, corrected at 13:05:** my comparison script read a
    `tokens` key that the files do not have (they store `token_ids`) and compared dict keys. See the 13:05 entry.
- **10:55 d01 decoder on the 3060** (1024², AtomicChat's seed-42 PNG): cuda bf16 decode **0.229 s**, torch peak
  1,341 MiB (reserved 3,048), load 2.8 s; decoder half only (encoder dropped) 0.227 s, peak 761 MiB; cuda fp32 0.93 s;
  CPU fp32 8.1 s on a quiet host; CPU bf16 31 s. PSNR 36.0–36.1 dB in every mode. My error: the CPU bf16 encode took
  ~30 min per call (two calls), so this hold ran 63 min, over the ~30 min budget. bf16 on the CPU is never used.
- **11:57 b08 (control = cache 6000 + -bs)** ctl 74.33 / **cache 7000 75.39** (+1.4 %, server VRAM 10,276 MiB) /
  -t 5 73.88 / -t 8 73.79 / ctl 74.37. cache 7000 beats both controls for the second time (b05 +2.0 %): **accepted**.
  Threads: 6 (default) stays. **Plateau:** the last two accepted gains are +2.0 % and +1.4 %, and the next step
  (7500) gave +0.2 %. The decode hill-climb stops here, at 75.4 tok/s on the capped sample.
  `serve.sh` defaults are now the tuned config (`configs/09-tuned.json`). `tools/nli.py decode` drops the encoder
  before moving the decoder to the GPU. Next: qualification (b09 tuned images, determinism, 1248×832, -np 2/4
  throughput; b10 stock images at the same seed).
- **12:31 b09 qualification, tuned default (`configs/09-tuned.json`, serve.sh with no overrides)**
  - 8 prompts × 1024×1024, seed 42: **8/8 valid** (4,176 tokens each), decode median **68.69 tok/s** (65.9–73.7),
    wall median **61.5 s** (57.4–64.1), TTFT 0.69–1.35 s (1.35 s = first request on a fresh server). Server VRAM
    10,250 MiB, card 11,219 MiB with the desktop; RSS high-water 25.1 GB; cgroup peak 24.3 GB (page cache included).
  - 1248×832 (fox, poster): 2/2 valid, 4,123 tokens, 70.75 / 73.64 tok/s, 59.3 / 56.7 s.
  - Capped control in the same hold (c09-ctl) 76.83 tok/s: a full image runs ~11 % below the capped sample
    (the lower rows hit the cache less well; the sample is the top 18 rows).
  - **Parallel slots** (capped 1,200-token samples at once): -np 2 **99.1 tok/s aggregate** (51.2 each), -np 4
    **127.0 tok/s aggregate** (32.5 each), server VRAM 10,348 / 10,520 MiB. Full images at -np 4 not run.
  - Decoder on the freed GPU (bf16, encoder dropped): load 2.7 s, **0.228 s per 1024² image** (first call 0.55 s),
    peak 756 MiB. 11/11 decodes finite.
- **12:53 b10 stock --fit (config 01) at seed 42** fox/sign/portrait: 3/3 valid, **38.70 tok/s, 108.6 s** per
  1024² image (server VRAM 9,778 MiB). Same seed-42 fox tokens as s02 the evening before (identical 4,176 tokens).
- **13:05 Determinism and tuned-vs-stock (correct comparison of `token_ids`):**
  - Same config, fresh server: identical. q09 fox repeat = q09 fox (4,176/4,176); stock c03-ctl-a = c03-ctl-b and
    q10 = s02 (seeds 1–6, 42); cache-6000 controls c06-ctl-a = c07-ctl-a = c07-ctl-b; c07-bs = c08-ctl-a.
  - One exception: c08-cache7000 and c09-ctl have the same flags and env and diverge at token 15–17 for all six
    seeds (40 min apart, another agent's jobs in between). Cause not found. So a seed reproduces an image on this
    config in practice, but that is not guaranteed across restarts.
  - Across configs the streams **diverge at token 15**, the first visual code after the 15-token size header
    (`<|img_start|>height=1024 width=1024<vis_row>`), in every case: stock vs cpu-moe, cache size, -bs, share, -t 5.
    Different expert placement means different float sums, and sampling at temperature 0.9 over 196k codes turns a
    tiny logit change into a different first code. **The tuned image at seed 42 is a different image from the stock
    image at seed 42**, not a degraded copy of it. ub 256, -t 12 and load-mode none do keep the cache-6000 stream.
  - Images (looked at all 13): tuned fox, apples, stack, portrait, headphones and kite are clean. The tuned sign reads
    "FRESH BREAD AD / DAILY" (stock seed 42 spells it right). The tuned apples are a side view, not the top view
    asked for (count of 5 is right). The 1024² poster is right; the 1248×832 poster is a broken layout (a white
    panel with a diagonal cut, star on the text). The headphones carry a made-up logo glyph. Stock fox s42 has
    stray orange marks on a trunk; stock s43 has made-up CJK-like signs. On this small sample the defects come
    with the seed, not with the config; no score was computed.
