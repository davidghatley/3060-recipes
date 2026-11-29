# Ceilings: Qwen3.8-27B NariQ (3.0 and 2.5 bpw) on one RTX 3060 12 GB

Decode is bandwidth bound: bytes read per emitted token over measured GPU bandwidth. Prefill is compute bound:
FLOPs per token over a practical fraction of peak. Header facts from `runs/gguf-3.0bpw.txt` and `runs/gguf-2.5bpw.txt`
(`tools/gguf_info.py`, which knows the fork's TRL1–TRL6 types: ids 44–49, 16-weight blocks, 2 × bits bytes each,
from the fork's `nariq/FORMAT.md`).

| Input | Value | Source |
|---|---|---|
| GPU bandwidth | ~342 GB/s (measured on this card, device copy) | `../qwen35-3d-coder/RESULTS.md` |
| FP16 tensor throughput | ~51 TFLOPS dense (spec sheet); measured 30–31 TFLOPS effective in llama.cpp prefill of dense 27B/9B files on this card | `../ternary-bonsai-27b/THEORY.md`, `../qwen38-27b-family/PLAN.md` #11 |
| Usable VRAM | 12,288 MiB − ~0.8–1.0 GB desktop − ~0.3 GB CUDA context ≈ **10.8–11.1 GB** for weights + K/V + DeltaNet state + compute buffer | `../qwen38-27b-family/THEORY.md` |
| Layers | 64 (3 Gated DeltaNet : 1 full attention, full attention at 3, 7, …, 63); **no MTP layer** in either file (no `blk.64`, no `nextn` key) | gguf |
| Hidden / FFN / vocab | 5120 / 17408 / 248,320 | gguf |
| Attention | 24 query heads, 4 K/V heads, head dim 256 (16 full-attention layers) | gguf |
| Weight format | trellis codes (QTIP-style, after an exllamav3-like layout), TRL2–TRL6 mixed per tensor; per-tensor block Hadamard transforms on input/output; `token_embd` TRL2 decoded on the CPU from host memory; LM head in 16 frequency bands (TRL6 for the most frequent tokens down to TRL2) | gguf, `nariq/FORMAT.md` |

## The files (bytes from the headers)

| | 3.0 bpw | 2.5 bpw |
|---|---:|---:|
| File | 10,123,626,592 B | 8,443,119,712 B |
| All tensors | 10.112 GB | 8.432 GB |
| `token_embd` (TRL2, host memory, one row read per token) | 0.318 GB | 0.318 GB |
| LM head (16 bands) | 0.41 GB | 0.40 GB |
| **Read per token on the GPU** (all but `token_embd`) | **9.79 GB** | **8.11 GB** |
| FFN (gate/up/down) | 6.41 GB | 5.33 GB |
| Layer sizes | 101–200 MB (the middle layers 23–50 get more bits) | 95–182 MB |

## Memory per token of context

K/V: 16 attention layers × 2 (K, V) × 4 heads × 256 elements (same as every Qwen3.8-27B file).

| | f16 / bf16 | q8_0 | q4_0 |
|---|---:|---:|---:|
| K+V per token | 64 KiB | 34 KiB | 18 KiB |
| 16k | 1.07 GB | 0.57 GB | 0.30 GB |
| 32k | 2.15 GB | 1.14 GB | 0.60 GB |
| 64k | 4.29 GB | 2.28 GB | 1.21 GB |
| 128k | 8.59 GB | 4.56 GB | 2.42 GB |

DeltaNet state: 48 layers × 48 heads × 128 × 128 × 4 B = 151 MB per sequence plus ~6 MB conv state.

## VRAM budget, everything on the GPU (no mmproj)

| | 3.0 bpw | 2.5 bpw |
|---|---:|---:|
| Weights on the GPU | 9.79 GB (9,340 MiB) | 8.11 GB (7,738 MiB) |
| Left of ~10.8–11.1 GB | ~1.0–1.3 GB | ~2.7–3.0 GB |
| After 0.16 GB state and ~0.3–0.5 GB compute | ~0.4–0.8 GB | ~2.1–2.5 GB |
| **Largest window, f16 / q8_0 / q4_0** | **~6–13k / ~12–25k / ~23–47k** | **~32–38k / ~60–72k / ~115–135k** |

So on this card the 3.0 bpw file (the card's default) has a short window, and the 2.5 bpw file is the one with room.
The mmproj (0.93 GB BF16) costs about one tier of window: with it, 3.0 bpw has almost nothing left.
The card's "≈135K on a 24 GB GPU" for 3.0 bpw with BF16 K/V and the mmproj is consistent with these sizes
(24 GB − 10.1 − 0.93 ≈ 13 GB → ~8.6 GB K/V at 135k + compute).

## Decode ceiling (one sequence, no speculation)

Bytes per emitted token = weights on the GPU + DeltaNet state read and written (~0.31 GB) + K/V at the working depth.
tok/s = 342 GB/s ÷ bytes.

| Depth | 3.0 f16 | 3.0 q8_0 | 3.0 q4_0 | 2.5 f16 | 2.5 q8_0 | 2.5 q4_0 |
|---|---:|---:|---:|---:|---:|---:|
| 0 | **33.9** | 33.9 | 33.9 | **40.6** | 40.6 | 40.6 |
| 8k | 32.1 | 32.9 | 33.4 | 38.2 | 39.3 | 39.9 |
| 16k | – | 32.1 | 32.9 | 36.0 | 38.0 | 39.2 |
| 32k | – | – | 32.0 | 32.4 | 35.8 | 37.9 |
| 64k | – | – | – | – | 32.0 | 35.5 |
| 128k | – | – | – | – | – | 31.5 |

**What the kernels are likely to reach.** Trellis codes are ALU-heavy to decode (each 16-weight tile is expanded from
a bitstream through a hash/LUT step before the multiply), so on a card with little compute per byte they are often
not bandwidth bound:
- nari-labs' own decode on the RTX PRO 6000 (~1.79 TB/s): 88.9 tok/s at 4k for 3.0 bpw = ~0.9 TB/s effective, **~50%**
  of that card's bandwidth. Their card and release notes say Ampere/Ada/Hopper are "slower than comparable GGUFs
  for now" and that the kernels were tuned for SM120.
- Kintsugi-27B (EXL3 trellis, 2.47 bpw, author's fork) on this same 3060: ~16 tok/s plain on 10.5 GB = ~168 GB/s,
  **~49%** of bandwidth (`../kintsugi-27b/RESULTS.md`).
- If NariQ lands at the same ~50%: ~17 tok/s (3.0) and ~20 tok/s (2.5) at depth 0. Bytes-scaling the card's PRO 6000
  figure to 342 GB/s gives the same ~17 tok/s for 3.0. A compute-bound kernel would scale by ALU instead (the PRO 6000
  has ~10× the FP32 rate of a 3060 but only ~5× the bandwidth), which would put it nearer 9–10 tok/s.

## Speculation ceiling

- **MTP:** not available. Neither file has the MTP layer (card: "still to be quantized").
- **DFlash / EAGLE3 drafters** that share the target's embedding and LM head are refused by the fork's own check
  (`src/llama-context.cpp`: "the target has no plain one to share (missing, or trellis-coded)"). The DFlash2 drafter
  on disk (`kintsugi-27b/dflash-Qwen3.8-27B-Q4_0.gguf`, 1.08 GB) has no `token_embd` / `output`, so it falls under this.
- **A separate draft model** with its own embedding and head is allowed: `Qwen3.5-0.8B-Q8_0` (0.82 GB, same `qwen35`
  tokenizer, on disk in `qwen3.5-4b-3d-coder/draft/`) is the only candidate already on disk. It only fits next to the
  2.5 bpw file. Its gain depends on the verify cost: the fork's kernels are "tuned for single-token decode"; if a
  4-row verify costs ~4× a 1-row step (ALU-bound gemv), drafting cannot pay. The first measurement is
  `llama-bench -p 1,2,4,8 -n 0`: the cost of a k-token forward relative to one token.

Bytes-only, with draft reading 0.82 GB + its state per drafted token and the target verifying n+1 tokens at the cost of
one step (the optimistic case), at 2.5 bpw and per-token acceptance `a`:

| Draft n | a = 0.5 | a = 0.7 |
|---|---:|---:|
| 2 | 1.75 tok/step ÷ (8.42 + 1.64 GB) → 59 tok/s | 2.19 → 74 |
| 4 | 1.94 ÷ (8.42 + 3.28) → 57 | 2.77 → 81 |

These are upper bounds; the realistic test is the verify cost.

## Prefill ceiling

FLOPs per token are the block matmuls: 2 × ~24.4 B language params ≈ 48.7 GFLOP, plus attention ≈
4 × 16 layers × (24 × 256) × position, plus the input/output Hadamard rotations (small). Trellis tiles are decoded to
FP16 for a tensor-core GEMM (`libtrellis/src/gemm.cu`), so the tensor rate and the decode overhead set prefill, not
the bits.

| Prompt | avg position | GFLOP/token | at 25 TFLOPS | at 31 TFLOPS (measured family rate) |
|---|---|---|---:|---:|
| 8k | 4k | 50.3 | 497 | 616 |
| 32k | 16k | 55.0 | 455 | 564 |
| 64k | 32k | 61.3 | 408 | 506 |
| 128k | 64k | 73.9 | 338 | 419 |

Kintsugi's trellis prefill on this card: 600–660 tok/s at 3–26k, so the decode overhead of trellis tiles in prefill
is small there.

## TTFT and startup floors

- TTFT ≈ N / prefill rate: 8k ≈ 13–16 s, 32k ≈ 57–70 s.
- Startup: 8–10 GB from the page cache at ~10 GB/s plus CUDA init ≈ 2 s warm; cold from the Micron NVMe
  (1.3–1.4 GB/s) ≈ 7–8 s.

## Measured against these ceilings (PLAN.md b01–b19)

| | Predicted | Measured | Note |
|---|---|---|---|
| Plain decode d0, 3.0 bpw | 33.9 ceiling; ~17 if ~50% like Kintsugi | **21.9–22.6** (65–67%) | b02 llama-bench 22.58, b13 server 21.90 |
| Plain decode d0, 2.5 bpw | 40.6 ceiling; ~20 at ~50% | **23.0–23.8** (57–59%) | b01 23.84, b14 22.96; the smaller file is only ~5% faster, so the kernels are partly ALU-bound here |
| k-token forward (verify cost) | "if ~4× for 4 rows, drafting cannot pay" | **1.15× for 4 rows, 1.20× for 8, 1.55× for 16** | b01: verify is nearly free, which is why the 0.8B draft pays |
| Draft-model decode, 2.5 bpw (n 8) | 57–81 bytes-only upper bound (n 4) | **41.9** fresh code, thinking off; 25.7 thinking on | b12; acceptance 0.85 / 0.69 |
| Largest window 3.0 bpw, f16 / q8_0 / q4_0 | ~6–13k / ~12–25k / ~23–47k | 12k / 20k / **40k** loaded with ~0.6 GB left | b09 |
| Largest window 2.5 bpw, q8_0 / q4_0 | ~60–72k / ~115–135k | 64k / **112k** | b09; 128k OOMs on the first request |
| Prefill 8k | 497–616 practical | **360–372** (60–75% of the practical range) | b12–b14: trellis prefill is slower than Kintsugi's 600+ on the same card |
| Prefill 105k, 2.5 bpw | ~340–420 at 128k | 272.7 | b14 |
| Startup, warm cache | ~2 s | 1.7–3.3 s (15 s for the first 3.0 load) | b12–b18 |
