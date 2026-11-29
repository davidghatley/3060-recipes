# Nemotron-Labs-Image on one RTX 3060: theoretical ceilings

Method from [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill)
(`references/ceilings.md`): bytes read per generated token over measured bandwidth for decode, FLOPs for prefill.
An image is one long decode: 1024×1024 is 4,096 visual tokens + 64 row markers + ~16 framing/header tokens ≈ 4,176
generated tokens after a ~80-token prompt, so wall time per image ≈ 4,176 ÷ decode tok/s. Prefill does not matter.

## Measured hardware

| What | Value | Source |
|---|---|---|
| RAM read bandwidth | **57.1 GB/s** at 6 threads | `../inkling-2-mini/runs/membw.txt` (`../flint/tools/membw.c`) |
| VRAM bandwidth | **342 GB/s** | device copy, `../qwen35-3d-coder/tools/gpubw.py` |
| PCIe | Gen4 x16, ~14 GB/s host→GPU seen during prefill | `../flint/THEORY.md` |
| Usable VRAM | 12,288 MiB card; `gpu_run --status` reported 11,155 MiB usable (desktop ~1.1 GB) | 2026-11-28 21:24 |
| Per MoE layer GPU overhead | ~0.48 ms per MoE layer application on this engine family and card | `../inkling-2-mini/THEORY.md` |

## Model (from the GGUF header, `runs/gguf-info-q4km.txt`)

- `nemotron_h_moe`, 52 blocks: 23 Mamba-2 (inner 4096, state 128, 8 groups), 23 MoE (128 routed experts, top-6,
  expert FFN 1856 relu², no gate; 1 shared expert FFN 3712), 6 attention (32 q heads, 2 KV heads, head dim 128).
  Hidden 2688. Vocabulary 327,680 (131,072 text + 3 framing + 196,560 visual codes + padding).
- AtomicChat "Q4_K_M" is mostly Q5_0 and Q8_0 because the dimensions (2688, 1856) do not fit K-quant blocks:
  Q5_0 15.55 GiB, Q8_0 7.93 GiB, Q4_K 0.17 GiB, F32 0.03 GiB.
- Routed experts: **21.26 GiB** (22.83 GB). 11 MoE layers have Q8_0 down projections (1,065.8 MiB per layer),
  12 have Q5_0 (837.4 MiB). Per expert: 8.33 or 6.54 MiB.
- Everything else: 2.42 GiB, of which the LM head `output.weight` is **Q8_0, 892.5 MiB** (327,680 × 2688) and the token
  embedding Q5_0 577.5 MiB (row lookup, stays on the CPU).

## Decode ceiling (single image)

Bytes read per generated token:

| Part | Bytes/token |
|---|---:|
| Routed experts: 6/128 of each MoE layer: 11 × 52.39 MB + 12 × 41.16 MB | **1.070 GB** |
| LM head (Q8_0, full 327,680 rows every token: every token is sampled) | 0.936 GB |
| Mamba in/out projections (23), shared experts (23), attention (6), routers | 1.00 GB |
| Mamba conv + SSM state read and write (23 × ~2.1 MB, F32) | ~0.1 GB |
| KV at depth 4k (6 layers × 2 × 2 heads × 128 × 2 B = 6 KB/token, f16) | 0.025 GB |
| Non-expert total | **~2.06 GB** |

Placement scenarios (the RAM and GPU parts of each layer run one after the other, so the times add):

| Placement | RAM bytes @ 57.1 GB/s | VRAM bytes @ 342 GB/s | Ceiling | s per 1024² image |
|---|---:|---:|---:|---:|
| Every routed expert in RAM (`--cpu-moe`) | 1.070 GB → 18.7 ms | 2.06 GB → 6.0 ms | **40.4 tok/s** | 103 s |
| ~8 GiB of experts fixed on the GPU (≈ what fits beside 1.9 GiB of non-expert weights and buffers) | 0.668 GB → 11.7 ms | 2.46 GB → 7.2 ms | **52.9 tok/s** | 79 s |
| MoE cache of ~7 GiB with an 85% hit rate (if image tokens reuse hot experts; ComfyUI port reports 88.7% on 12 GB) | 0.16 GB → 2.8 ms | 2.97 GB → 8.7 ms | **87 tok/s** | 48 s |
| Everything on the GPU (needs ~23.7 GiB, does not fit) | 0 | 3.13 GB → 9.2 ms | 109 tok/s | 38 s |

Engine overhead: on this engine family a MoE layer application costs ~0.48 ms on the GPU regardless of size
(Inkling round 2), so 23 MoE layers alone are ~11 ms per token, plus 23 Mamba-2 layers. That puts a fixed floor of
the order of 12–15 ms per token under every row above, which is why AtomicChat's A100 (1.5 TB/s) measured only
115 tok/s on this file: the practical ceiling is re-derived from measurement once the first runs exist (below).

Sampling: every token samples from all 327,680 logits (top-k off, top-p 1.0). On the CPU that is a 1.3 MB logits copy
plus a softmax and a sort-free draw over 327k entries, ~1–2 ms per token: 3–7% of a 25 ms step. `--backend-sampling`
moves it to the GPU (lever).

## Memory budget

| Item | MiB |
|---|---:|
| Non-expert weights on the GPU (all but `token_embd`) | ~1,900 |
| KV, 6,144 tokens, f16 | 36 |
| Mamba state | ~50 |
| Compute buffer + CUDA context | ~700–1,200 (ubatch, the 327,680-wide output) |
| Left for routed experts | **~7,500–8,300**: 7–9 MoE layers fixed on the GPU, or the same as MoE-cache space |

RAM: the 25.4 GB file sits in page cache (or `--load-mode none` anonymous memory for the experts); gpu_run's cap
counts page cache, so `GPU_RUN_MEM=44G`.

Decoder (NVIDIA L24SQ ViT, 24 layers, width 1024, ~300M parameters in the decoder half): bf16 weights ~0.6 GiB;
at 1024² it runs attention over 4,096 patches. A100: 37 ms (NVIDIA) to 0.39 s (AtomicChat, including model call
overhead). On the 3060 it is expected to stay well under a few seconds on the GPU, i.e. <5% of an image.

## Prefill / TTFT
~80 prompt tokens × ~7.5 GFLOP ≈ 0.6 TFLOP: with experts in RAM the step is bound by copying or computing the touched
experts once, ~0.2–0.5 s. Not a lever.

## Startup floor
25.4 GB from page cache (warm) is a few seconds of mapping plus ~2 GiB of uploads; cold from the Micron NVMe at
~1.3 GB/s it is ~20 s. With `--load-mode none` the experts are copied into anonymous memory (~21 GiB at memcpy speed).

## Measured against the ceilings (PLAN b03–b10)

| Placement | Ceiling | Measured (capped sample / full 1024² image) | Share of its ceiling |
|---|---:|---:|---:|
| `--cpu-moe`, no cache | 40.4 tok/s | 32.31 / not run | 80 % |
| stock `--fit` (llama.cpp's own split) | ~45–53 tok/s | 38.4–38.7 / 38.70 | ~75–85 % |
| ~8 GiB of experts fixed on the GPU (`--n-cpu-moe 36`) | 52.9 tok/s | does not load: the 1,114 MiB compute buffer no longer fits | — |
| `--cpu-moe` + 7000 MiB MoE cache + `-bs` (**tuned**) | 87 tok/s at 85 % hits | 75.4–76.8 / **68.69** | 79 % (full image) |
| everything on the GPU | 109 tok/s | does not fit | — |

- The cache hit rate is not printed at the default log level; the cache-size curve stands in for it: 4000 → 61.6,
  5000 → 64.5, 6000 → 65.5–66.0, 7000 → 67.2, 7500 → 66.0 tok/s (without `-bs`). The curve flattens past 6000 MiB,
  so the hot set of experts for image tokens fits in ~6–7 GB.
- `--backend-sampling` gave +13 % (65.8 → 74.4): sampling 327,680 logits on the CPU cost ~1.7 ms of a 15.2 ms step,
  matching the 1–2 ms estimate above.
- A full image runs ~11 % below the capped sample (68.7 vs 76.8 tok/s). The sample is the top 18 rows; lower rows of
  a picture use less cache-resident experts.
- **Practical ceiling for this card and engine:** the tuned step is 14.6 ms per token on a full image. At an 85 % hit
  rate the bandwidth floor is 11.5 ms (above). The ~3 ms gap is the fixed per-layer cost of 23 MoE + 23 Mamba
  layers and the misses computed on the CPU. Closing it would take kernel work or a higher hit rate, not flags.
  Every remaining flag lever measured under +2 % (PLAN b08).
- Several images at once: -np 4 gives 127 tok/s aggregate (capped samples), 1.65× one stream, because the four
  streams share each expert read.

### Decoder on the 3060 (PLAN d01, b09)
| Device / dtype | Decode 1024² | Peak memory | PSNR of a round trip |
|---|---:|---:|---:|
| cuda bf16, decoder half only (what `generate.sh` runs) | **0.228 s** | 756–761 MiB VRAM | 36.1 dB |
| cuda bf16, full tokenizer model | 0.229 s | 1,341 MiB (3,048 reserved) | 36.05 dB |
| cuda fp32 | 0.93 s | 2,676 MiB | 36.04 dB |
| CPU fp32, quiet host | 8.1 s | RAM | 36.04 dB |
| CPU bf16 | 31 s (and ~30 min to encode) | RAM | 36.11 dB |

The decoder is 0.4 % of an image's wall time on the GPU. Loading it takes 2.7 s.
