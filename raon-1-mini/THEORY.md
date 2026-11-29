# Raon-1-mini on one RTX 3060: theoretical ceilings

Method from [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill)
(`references/ceilings.md`). For decode: bytes read per token over measured bandwidth. For prefill: bytes moved per
micro-batch over the PCIe rate, or FLOPs over practical tensor throughput.

## Measured hardware

| What | Value | Source |
|---|---|---|
| RAM read bandwidth | **57.1 GB/s** at 6 threads (re-measured here: see below) | `../flint/tools/membw.c`; `runs/membw.txt` |
| VRAM bandwidth | **342 GB/s** (re-measured here: see below) | `../qwen35-3d-coder/tools/gpubw.py`; `runs/gpubw.txt` |
| PCIe | Gen4 x16, ~14 GB/s host→GPU seen during prefill | `../flint/THEORY.md` |
| Usable VRAM | 12,288 MiB card minus ~1 GB held by the desktop | `nvidia-smi` |

## Model (from the GGUF header, `runs/gguf-info-model.txt`)

- Arch `raon1`, 25 blocks, hidden 2560, vocabulary 259,840 (untied LM head, Q6_K, 0.55 GB).
- Attention: 18 Raon Delta Attention layers (a KDA variant with separate erase and write gates; fixed-size state,
  40 heads × 128×128 f32 = 2.6 MB per layer). Every fourth layer (3, 7, 11, 15, 19, 23) and the last layer (24) are
  gated MLA (q_lora 576, kv_lora 512, rope 64; NoPE model). **Only those 7 layers have a KV cache**: 576 values per
  token per layer, so 8,064 B/token at f16 and 4,284 B/token at q8_0. A 262,144-token window is **2.11 GB at f16**
  and 1.12 GB at q8_0. The RDA state adds 47 MB in total, whatever the context.
- FFN: layer 0 dense (12,032); layers 1–24 have 128 routed experts (top-6, expert FFN 1,088, sigmoid router with
  a selection bias) and 1 shared expert. SiTU-GLU activation. Raon-mHC with 4 residual streams (fused CUDA ops in this
  fork). Reasoning-effort steering vectors on layers 12/14/16/18/20.
- Q4_K_M tensor bytes: routed experts **17.11 GB** (gate/up Q4_K; down Q8_0 on 12 layers and Q5_0 on 12 layers:
  744 or 616 MiB per layer, 5.3 MiB per expert on average). Everything else 2.19 GB read per token (attention Q6_K/Q8_0,
  shared experts, mHC BF16/F32, LM head). Token embedding 0.37 GB (a row lookup, not read in full).
- Drafter (`runs/gguf-info-dflash.txt`): DFlash2, 5 layers, block size 8, reads the target's hidden states from
  layers 2/7/12/17/22 (the mHC streams, 4 × 2560), has no LM head of its own (it uses the target's), Q8_0, 0.73 GB.

## Decode ceiling (single user)

| Part | Bytes/token |
|---|---:|
| Routed experts: 24 layers × 6/128 of 17.11 GB | **0.802 GB** |
| Non-expert (attention, shared experts, dense layer 0, mHC, router, LM head) | **2.19 GB** |
| KV read at depth d, f16: 8,064 B × d | 0.26 GB at 32k, 1.06 GB at 128k, 2.11 GB at 262k |
| same at q8_0: 4,284 B × d | 0.14 / 0.56 / 1.12 GB |

Placement scenarios (the RAM and GPU parts of each layer run one after the other, so times add):

| Placement | RAM @ 57.1 GB/s | VRAM @ 342 GB/s | Ceiling, empty | 128k (f16 KV) | 262k (f16 KV) |
|---|---:|---:|---:|---:|---:|
| Every routed expert in RAM (`--cpu-moe`), no cache | 0.802 GB → 14.0 ms | 2.19 GB → 6.4 ms | **48.9 tok/s** | 42.5 | 37.6 |
| Everything on the GPU (needs ~18.4 GB + KV, does not fit) | 0 | 2.99 GB → 8.8 ms | **114 tok/s** | 75 | 58 |

The MoE cache sits between those two rows. If a share h of expert reads hit the cache, the RAM term is
14.0 × (1 − h) ms. Engine overhead (kernel launches, the mHC mixes, router, RDA scan) is not in this table. Maxwell,
a similar mHC MoE with 45 layers, measured 13.5 ms fixed on this card where bandwidth predicts 8.1 ms
(`../maxwell-v1-flash/THEORY.md`). Raon has 25 layers, so a practical ceiling is re-derived from measurement below.

## Speculative decoding (DFlash2) with experts in RAM

The drafter proposes a block of up to 8 tokens in one pass: 0.73 GB of drafter weights plus a pass over the target's
0.55 GB LM head for the block, about 3.7 ms at VRAM bandwidth. The target then verifies n+1 tokens in one batch. With
experts in RAM, that batch reads the **union** of the experts its tokens route to. For independent uniform routing
that is 128 × (1 − (122/128)^k) experts per layer for k tokens: 6, 11.7, 17.2, 22.4 and 27.4 for k = 1–5, and 40.3
for k = 8. So the RAM term of a verify step grows ~3.7× at k = 4 and ~6.7× at k = 8, while plain decode reads 6.
Adjacent tokens' routing is correlated, so the real union is smaller. The cache absorbs part of it.

Rough prediction with no cache: n = 3 (k = 4) costs 52 + 6.4 + 3.7 ≈ 62 ms per step. That beats plain decode
(20.4 ms/token) only if a step yields more than 3.0 tokens, i.e. nearly every draft token is accepted. n = 7 costs
~107 ms per step and needs > 5.2 tokens. **So DFlash2 is expected to lose or tie with every expert in RAM.** It can win
only where the expert reads are mostly in VRAM: a large hit rate in the MoE cache, or layers pinned on the GPU.
This is a prediction to test, not a result.

## VRAM budget (262k window)

| Item | MiB |
|---|---:|
| Non-expert weights on the GPU (all but token_embd) | ~2,090 |
| KV, 262k, f16 / q8_0 | ~2,016 / ~1,071 |
| RDA state + conv state | ~50 |
| Compute buffers + CUDA context | ~1,000–2,000 (grows with ubatch) |
| Desktop | ~1,000 |
| Drafter (if used): weights + its 2k sliding-window cache + compute | ~900–1,200 |
| **Left for routed experts** (f16 KV, no drafter) | **~5,000–6,000** → 7–9 static MoE layers at 616–744 MiB, or ~30% of the experts as MoE cache |

The window costs little on this model (7 KV layers), so the full 262k fits next to a sizeable cache.

## Prefill ceiling

- Compute: 4.3B active → 8.6 GFLOP/token. MLA attention for one token at position p costs
  2 × (192 + 128) × 40 heads × 7 layers × p ≈ 0.18 MFLOP × p if the kernel expands the latent (prefill form). That is
  22 GFLOP/token at the middle of a 250k prompt. The absorbed form (576/512-dim dot products) costs ~3.4× that. At
  ~25 TFLOP/s practical on the 3060: ~2,900 tok/s at short context, and roughly 800 (expanded) or 300 (absorbed)
  tok/s averaged over a 250k prompt.
- Transfer: with op offload on, llama.cpp copies every RAM-resident expert tensor to the GPU once per micro-batch:
  17.1 GB at ~14 GB/s = 1.22 s. That caps prefill at **~420 tok/s at ub 512, ~840 at ub 1024, ~1,700 at ub 2048,
  ~3,400 at ub 4096**. Experts already in VRAM (static layers, perhaps the cache) cut that. So ubatch is the main
  prefill lever at short context, bounded by its compute buffer in VRAM. At long context attention compute takes over.

## Startup floor

19.7 GB of weights from the page cache (a few seconds) or the Micron NVMe (~1.3–3 GB/s → 7–15 s), plus CUDA init,
the MoE cache allocation and KV allocation.

## Practical ceiling, from measurement

`runs/bench/lb01-ncmoe-sweep.log` (llama-bench tg128, f16 KV, empty context) puts 24 / 21 / 18 / 16 layers' experts in
RAM and reads 37.86 / 40.61 / 43.89 / 46.03 tok/s. A straight line fits all four within 0.07 ms:

    ms per token = 12.23 + 0.590 × (layers whose experts are read from RAM)

- Bandwidth predicts 0.585 ms per layer read from RAM minus ~0.10 ms saved on the GPU, so the RAM path runs at ~85%
  of the 57.1 GB/s measured on a quiet host.
- **Practical ceiling with every expert on the GPU** (does not fit; 17.1 GB of experts): 12.23 ms → **81.8 tok/s**.
- **Practical ceiling with every expert in RAM and no cache**: 12.23 + 24 × 0.590 = 26.4 ms → **37.9 tok/s**.
- The 12.23 ms fixed part is ~2.2× the 5.5 ms the non-expert bytes cost at 342 GB/s: the 18 delta-attention layers,
  the mHC stream mixing and the 259,840-wide LM head are kernel- and launch-bound at one token, not byte-bound.
- A MoE cache that catches a fraction h of the expert reads moves the point along the line: 51.1 tok/s (row 3)
  is 12.4 RAM-layer equivalents, so h ≈ 0.48 with 4900–5000 MiB of cache.
- The best undrafted point measured (row 4, q8_0 KV + 5900 MiB cache, 54.8–55.4) is 67% of the all-GPU practical
  ceiling. The drafter is the lever that goes past the per-token line, because a verify batch shares the fixed
  12.23 ms and, at depth, one pass over the latent KV cache.

At depth the line no longer holds: `lb02` / `lb03` show attention compute, not KV bytes, sets the cost (18.8 ms
extra per token at 131k with f16 KV where the bytes cost 3.1 ms).
