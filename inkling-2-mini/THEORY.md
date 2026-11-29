# Inkling-2-Mini on one RTX 3060: theoretical ceilings

Method from [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill) (`references/ceilings.md`): bytes read per token over measured bandwidth for decode; bytes moved per micro-batch over the PCIe rate, or FLOPs over practical tensor throughput, for prefill.

## Measured hardware (2026-11-20)

| What | Value | How |
|---|---|---|
| RAM read bandwidth | 25.9 GB/s (1 thread), 51.1 (4), **57.1 (6)**, 54.1 (8), 56.1 (12) | `../flint/tools/membw.c`, 2 GiB AVX2 sum, best of 5, idle host 17:32 (`runs/membw.txt`; an earlier run during a download gave 54.2) |
| VRAM bandwidth | 342 GB/s | device copy, measured earlier on this card (`../qwen35-3d-coder/tools/gpubw.py`) |
| PCIe | Gen4 x16; flint saw ~14 GB/s host→GPU during prefill | `../flint/THEORY.md` |

## Model (from the IQ4_NL GGUF header, `runs/gguf-iq4nl.txt`)

- 24 physical layers, hidden 2304, 24 q heads / 8 KV heads × 128. 128 routed experts top-8, expert FFN 1152, no shared expert.
- Loop: layers 6–17 run 3 times (`loop.start 6, end 18, count 3`), so a token does **48 layer applications**.
- llama.cpp (#32694) makes 48 cache slots: slots 24–47 alias the physical weights of 6–17 (`layers[il] = layers[layer_phys(il)]`), and each pass is its own graph node. **Expert reads are not deduplicated across passes**: each pass does its own `mul_mat_id` and routes independently, so the 8 experts of each pass are read again.
- Attention: 20 sliding-window layers (1024) and 4 global layers (5, 11, 17, 23). Globals 11 and 17 sit in the core, so there are **8 global KV slots** and 40 SWA slots. Short conv state per slot (kernel 4).
- IQ4_NL tensor bytes: experts 14.71 GiB (layers 0–19 IQ4_NL, 547 MiB/layer = 4.27 MiB/expert; layers 20–23 Q8_0, 1033 MiB/layer = 8.07 MiB/expert); attention + loop controllers 0.75 GiB (Q8_0 + F32); LM head 0.46 GiB and token embeddings 0.46 GiB (Q8_0).

## Decode ceiling (single user)

Bytes per token, IQ4_NL:

| Part | Applications/token | Bytes/token |
|---|---:|---:|
| Experts, layers 0–5, 18–19 (IQ4_NL) | 8 × 8 experts | 0.287 GB |
| Experts, core 6–17 (IQ4_NL), 3 passes | 36 × 8 experts | **1.290 GB** (70% of expert bytes) |
| Experts, layers 20–23 (Q8_0) | 4 × 8 experts | 0.271 GB |
| Attention/norm/conv weights (~28.8 MB/layer app) + loop controllers (9.4 MB, passes 2–3) | 48 + 24 | ~1.61 GB |
| Router (F32), LM head (Q8_0) | | ~0.55 GB |
| KV at short context | | small |

Placement scenarios (CPU and GPU parts of each layer run one after the other, so times add):

| Placement | RAM bytes @ 57 GB/s | VRAM bytes @ 342 GB/s | Ceiling |
|---|---:|---:|---:|
| All experts in RAM (`-ot exps=CPU`, baseline) | 1.85 GB → 32.5 ms | 2.16 GB → 6.3 ms | **~26 tok/s** |
| Core experts (6–17, 6.41 GiB) on GPU, rest in RAM | 0.56 GB → 9.8 ms | 3.45 GB → 10.1 ms | **~50 tok/s** |
| Everything on GPU (needs ~16.5 GiB, does not fit) | 0 | 4.0 GB → 11.8 ms | ~85 tok/s |

So putting the looped core's experts on the GPU first is worth ~2× by itself: every byte there is read 3 times per token.

VRAM budget for "core on GPU": 1.24 GiB dense + 6.41 GiB core experts + KV + SWA + compute buffers ≈ 8 GiB + KV.

Measured compute buffers (PLAN #1, #4):
- ~6.7 GB of op-offload staging when every expert is in RAM, ~0.9 GB with the core on the GPU;
- plus the per-head relative-bias mask, 190 B × n_kv × ubatch on master (~145 B with the F16 patch).

That, not the weights, sets the context and ubatch limits.

## KV cache

- Global slots: 8 × 2 (K,V) × 8 heads × 128 × 2 B (f16) = **32 KiB/token** → 2 GiB at 64k, 4 GiB at 128k. q8_0 halves it (~1.06 GiB at 64k, 2.1 GiB at 128k).
- SWA slots: 40 × (1024 + ubatch) × 4 KiB → 0.24 GiB at ub 512, 0.8 GiB at ub 4096.
- Fit at 64k f16 with the core on GPU: ~8 + 2 + 0.3 = ~10.3 GiB plus compute buffers: tight on a 12 GiB card shared with a desktop.

## Prefill ceiling

- Compute: ~5.4 B effective active params → ~10.8 GFLOP/token + attention. At ~25 TFLOP/s practical on the 3060 that is ~2,300 tok/s.
- Transfer: with experts in RAM llama.cpp copies each CPU expert tensor to the GPU per micro-batch, **per graph node**, so the core layers' experts are copied 3 times per ubatch. All experts in RAM: 44 × 547 MiB + 4 × 1033 MiB ≈ 28 GiB per ubatch → ~2.1 s at 14 GB/s → ~1,900 tok/s at ub 4096, ~240 tok/s at ub 512. Core on GPU: 8 × 547 + 4 × 1033 ≈ 8.4 GiB → 0.64 s per ubatch → compute bound at ub ≥ 2048.

## Round 2 (2026-11-22): what the smaller quants say about the decode ceiling

The byte-count ceilings above overstate what the GPU part can reach. Measured with every expert on the GPU (llama-bench, `runs/bench-r2c-*`):

| Quant, all on GPU | Bytes read per token (experts + dense + head) | Ceiling at 342 GB/s | Measured | Time per token |
|---|---:|---:|---:|---:|
| UD-IQ2_XXS | ~2.7 GB | ~125 tok/s | 43.4 tok/s | 23.0 ms |
| UD-Q2_K_XL | ~2.9 GB | ~118 tok/s | 41.7 tok/s | 24.0 ms |

- 23 ms for 48 layer applications is **~0.48 ms per application**, whatever the expert size. The GPU part is bound by per-layer overhead (many small kernels per expert layer), not by bandwidth.
- IQ4_NL with the core on the GPU takes 34.1 ms per token: the same ~23 ms plus ~11 ms for the 12 applications whose experts are read from RAM. THEORY's bandwidth figure for that RAM part was 9.8 ms, so the RAM part is close to its ceiling and the GPU part is not.
- UD-IQ3_XXS with the same 12 layers in RAM decodes at 29.2 tok/s against 29.3 for IQ4_NL, although its RAM experts are about 40% smaller. Smaller RAM experts did not buy time.
- So the practical ceiling for "everything on the GPU" on this engine and card is **~43 tok/s**, and for the IQ4_NL placement ~29 tok/s is already at it. What moves the number from here is fewer RAM applications (MoE cache, +10–12% at 32k), fewer target passes per token (DSpark, median +14–20%), or less per-layer overhead in the engine.

## DFlash2 drafter (2026-11-29): what speculative decoding can buy with experts in RAM

incoai/Inkling-2-Mini-DFlash2 drafts a block of 8 positions (up to 7 draft tokens) in one pass of a 5-layer, 2304-wide dense model that borrows the target's embeddings and LM head. The target then verifies the drafted tokens in one batch.

- **Draft cost.** About 0.5 GB of Q8_0 weights read once per block (~1.6 ms at 342 GB/s) plus the target's LM head for the candidate top-k, plus kernel overhead for 5 layers: a few ms per block.
- **Verify cost, GPU part.** The GPU part is bound by per-layer overhead (~0.48 ms per layer application, round 2), so a batch of a few tokens costs little more than one.
- **Verify cost, RAM part.** This is what limits the gain. Each verified token picks 8 of 128 experts per layer, so a batch of B tokens touches about 128 × (1 − (120/128)^B) distinct experts per RAM layer, assuming independent routing (real routing overlaps more, so this is an upper bound):

| Tokens verified (draft n + 1) | 2 | 3 | 4 | 5 | 6 | 8 |
|---|---:|---:|---:|---:|---:|---:|
| Distinct experts per RAM layer | 15.5 | 22.5 | 29.1 | 35.3 | 41.1 | 51.6 |
| RAM expert bytes vs one token | 1.9× | 2.8× | 3.6× | 4.4× | 5.1× | 6.5× |

- With the ~11 ms RAM part of a 34 ms token, verifying 8 tokens costs up to ~23 × ~1.3 + 11 × 6.5 ≈ 100 ms. At the card's mean accepted length of ~4–5 tokens per step (H200, SGLang), that gives ~40–50 tok/s at best; at 3 accepted tokens, ~30 tok/s, no gain. Short drafts (n = 2–4) cost much less per step and are likely the better trade on this layout. The sweep measures it.
- The 2-bit quants that fit whole on the GPU have no RAM part, so they should gain more (DSpark: +20% there vs +14% on IQ4_NL).
