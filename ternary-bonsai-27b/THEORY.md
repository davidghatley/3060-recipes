# Ceilings: Ternary Bonsai 2.5 27B on one RTX 3060 12 GB

Decode is bandwidth bound: bytes read per emitted token over measured GPU bandwidth. Prefill is compute bound:
FLOPs per token over a practical fraction of peak. Header facts from `runs/gguf-*.txt` (`tools/gguf_info.py`; the
script sizes the fork-only PTQ1_0 type, id 143, from the gaps between tensor offsets).

| Input | Value | Source |
|---|---|---|
| GPU bandwidth | ~342 GB/s (measured on this card, device copy) | `../qwen35-3d-coder/RESULTS.md` |
| FP16 tensor throughput | ~51 TFLOPS dense (spec sheet, not measured here); 50% practical = 25 TFLOPS. Measured on this card with other 27B/9B dense files: 30–31 TFLOPS effective in llama.cpp prefill | `../qwen38-27b-family/PLAN.md` #11, `../qwen35-9b-heretic/RESULTS.md` |
| Usable VRAM | 12,288 MiB − ~0.8–1.0 GB desktop − ~0.3 GB CUDA context ≈ **10.8–11.1 GB** for weights + K/V + DeltaNet state + compute buffer (measured 10.75–10.85 GB on the same model family) | `../qwen38-27b-family/THEORY.md` |
| Layers | 64 + 1 MTP layer (blk.64, `nextn_predict_layers = 1`, only in the `-mtp` files); 3 Gated DeltaNet : 1 full attention (full attention at 3, 7, …, 63) | gguf |
| Hidden / FFN / vocab | 5120 / 17408 / 248,320 | gguf |
| Attention | 24 query heads, 4 K/V heads, head dim 256 (16 full-attention layers) | gguf |
| Hadamard | `prism.hadamard.block_size = 1024`, sign-flipped Sylvester–Walsh–Hadamard on the input dimension of 401 weight matrices; the runtime rotates activations (FWHT) before each of them | gguf |

## The files (bytes from the headers)

| | PTQ1_0-mtp (fork) | Q2_0-mtp (stock llama.cpp) | Uncensored PTQ1_0 (no MTP) |
|---|---:|---:|---:|
| File | 6,232,818,944 B | 7,912,178,944 B | 5,993,834,848 B |
| Trunk blocks 0–63 | 5.424 GB (86 MB per DeltaNet layer, 81 MB per attention layer) | 6.960 GB (110 / 105 MB) | 5.424 GB |
| `output.weight` (LM head) | 0.278 GB (PTQ1_0) | 0.358 GB (Q2_0) | 0.278 GB |
| `token_embd` (lookup, host memory) | 0.278 GB | 0.358 GB | 0.278 GB |
| MTP layer blk.64 | 0.239 GB (Q4_0 attention/FFN + eh_proj) | 0.239 GB | – |
| Type | ternary, 1.75 bits per weight incl. the FP16 group scale (g128) | Q2_0, 2.25 bpw | as PTQ1_0 |

F32 tensors in the trunk (DeltaNet `ssm_alpha`, `ssm_beta`, conv, norms) are 0.10 GB of the trunk figure.
The trunk of the base PTQ1_0 and the PTQ1_0-mtp files is the same set of tensors (the MTP file only adds blk.64), so
AtomicChat's LoRA, made for the base PTQ1_0, addresses the same tensors in the MTP file.

## Memory per token of context

K/V: 16 attention layers × 2 (K, V) × 4 heads × 256 elements.

| | f16 | q8_0 | q4_0 |
|---|---:|---:|---:|
| K+V per token | 64 KiB | 34 KiB | 18 KiB |
| 32k | 2.15 GB | 1.14 GB | 0.60 GB |
| 64k | 4.29 GB | 2.28 GB | 1.21 GB |
| 128k | 8.59 GB | 4.56 GB | 2.42 GB |
| 262k | 17.2 GB | 9.13 GB | 4.83 GB |

DeltaNet state is fixed per sequence: 48 layers × 48 heads × 128 × 128 × 4 B = 151 MB, plus ~6 MB conv state.
llama.cpp keeps n+1 copies with MTP n (measured on the same family: 150 → 449 MiB at n=2, 599 at n=3) and the MTP
context adds its own K/V (one layer: 4 KiB per token at f16) and compute buffer.

## VRAM budget, everything on the GPU

| | PTQ1_0-mtp | Q2_0-mtp |
|---|---:|---:|
| Weights on the GPU (all but `token_embd`; MTP layer included when loaded) | 5.94 GB | 7.55 GB |
| Left of ~10.9 GB for K/V + state + compute | ~4.9 GB | ~3.3 GB |
| Largest window, f16 / q8_0 / q4_0 K/V (after ~0.15 GB state, ~0.5 GB compute) | ~65k / ~120k / ~230k | ~40k / ~75k / ~145k |

So the angle of this recipe: **the whole 27B fits on the card with room for a long window**, which none of the
4-bit or 3-bit Qwen3.8-27B files do (`../qwen38-27b-family/`: IQ3_XXS needs 0.4 GB of FFN in RAM even at 32k).
The compute buffer grows with the window (flash attention: 827 MiB at 128k, ub 512, measured on the same family),
so the long end needs a smaller ubatch, and MTP's extra state copies cost ~0.5 GB of window.

## Decode ceiling (one sequence, no speculation)

Bytes per emitted token = trunk + LM head + DeltaNet state read and written (~0.30 GB) + K/V at the working depth.

| Depth | K/V read (f16 / q8_0) | PTQ1_0: GB per token | PTQ1_0 ceiling (f16 / q8_0) | Q2_0: GB per token | Q2_0 ceiling (f16 / q8_0) |
|---|---|---|---|---|---|
| 0 | 0 | 6.00 | **57.0** | 7.62 | **44.9** |
| 8k | 0.54 / 0.29 GB | 6.54 / 6.29 | 52.3 / 54.4 | 8.16 / 7.91 | 41.9 / 43.2 |
| 32k | 2.15 / 1.14 GB | 8.15 / 7.14 | 42.0 / 47.9 | 9.77 / 8.76 | 35.0 / 39.0 |
| 60k | 4.03 / 2.14 GB | 10.03 / 8.14 | 34.1 / 42.0 | – | – |
| 120k | – / 4.28 (q4_0: 2.26) GB | – / 10.28 (8.26) | – / 33.3 (41.4) | – | – |
| 230k | q4_0: 4.34 GB | 10.34 | 33.1 | – | – |

Whether the ternary kernels reach the bandwidth wall on an Ampere consumer card is the open question: decoding a
PTQ1_0 row is more ALU work per byte than Q4_0 (base-3 digit unpacking, plus one 1024-point FWHT of the activations
per rotated matrix input). PrismML's own numbers (plain decode, `llama-bench tg128`): RTX 4090 112 tok/s on a
~1,008 GB/s card = 0.67 GB × 112 ≈ 640 GB/s effective, **63% of its bandwidth**; L40S 95 tok/s of 864 GB/s
(66%). If the 3060 lands at the same fraction: ~36 tok/s PTQ1_0 at depth 0. Q2_0 on stock llama.cpp has upstream
kernels; PrismML reports it at 109 vs 150 tok/s for the fork on an H200 (Q2_0 file both times).

## MTP ceiling

One draft pass reads the MTP layer (0.239 GB) and the LM head (0.278 GB) ≈ 0.52 GB, 9% of a full step (the head
is ternary, so drafting is cheap here, unlike `../qwen35-9b-heretic/` with its BF16 head). The verify pass reads
the trunk once for n+1 tokens, if the kernels stay bandwidth bound for a 2–4 row batch. With per-token acceptance
`a`:

| Draft n | GB per step (d0) | Tokens per step | a = 0.6 | a = 0.75 | a = 0.85 |
|---|---|---|---|---|---|
| 1 | 6.52 | 1 + a | 83.9 | 91.8 | 97.0 |
| 2 | 7.04 | 1 + a + a² | 95.2 | 112 | 125 |
| 3 | 7.56 | 1 + a + a² + a³ | 98.4 | 124 | 144 |

(PTQ1_0, tok/s, bytes only.) These are loose upper bounds: on this card the verify of a few tokens is not free
(`../qwen38-27b-family/PLAN.md` #9 measured +20 ms per extra token, though with weights partly in RAM) and the
ternary mat-vec kernels may be ALU bound, in which case a 4-row verify costs closer to 4× the ALU work. PrismML
reports 1.83–1.89× on the RTX 4090 with n=3, which is the realistic target ratio here.

## Prefill ceiling

llama.cpp computes the LM head only for the last prompt token, so prefill FLOPs per token are the block matmuls:
2 × 24.35 B language params = 48.7 GFLOP, plus attention ≈ 4 × 16 layers × (24 × 256) × position, plus the FWHT
rotations (1024 × log₂1024 × 2 FLOP per 1024 activations ≈ 20 FLOP per activation element, ~1.5 GFLOP per token).

| Prompt | avg position | GFLOP/token | at 25 TFLOPS | at 31 TFLOPS (measured family rate) | at 51 TFLOPS |
|---|---|---|---|---|---|
| 8k | 4k | 51.8 | 483 | 598 | 985 |
| 32k | 16k | 56.5 | 442 | 549 | 903 |
| 128k | 64k | 75.4 | 332 | 411 | 676 |
| 230k | 115k | 95.3 | 262 | 325 | 535 |

Ternary weights are expanded to int8 (or FP16) tiles for MMQ, so the tensor rate, not the 1.75 bpw, sets prefill.
PrismML's RTX 4090 numbers (pp2048 3,452 tok/s at ~165 TFLOPS FP16-accumulate-FP32) scale to ~540 tok/s on a 3060.

## TTFT and startup floors

- TTFT for a prompt of N tokens ≈ N / prefill rate (8k: ~14–17 s, 32k: ~58–73 s at the rates above).
- Startup: 5.9 GB from the page cache at ~10 GB/s plus CUDA init ≈ 1.5–2 s warm; cold from the Micron NVMe
  (1.3–1.4 GB/s measured) ≈ 5 s.

## Measured against these ceilings (see RESULTS.md)

- Plain decode d0: 47.5 tok/s = **83%** of 57.0. That is well above the 63% PrismML's 4090 numbers implied: the
  ternary kernels are close to bandwidth bound on Ampere.
- MTP n=3 d0: 89.9 (accept 0.80) = 68% of the bytes-only 133; thinking on 65.7 (accept 0.49) = 77% of 85.
- Prefill 8k: 572 = 96% of the 598 practical figure (31 TFLOPS).
- Window: the estimates above (~65k f16, ~120k q8_0, ~230k q4_0 without MTP) held: 64k f16 + MTP missed by 66 MiB,
  and 262k q4_0 fits without MTP. Two things were not in the budget:
  - the MTP context allocates its own one-layer K/V at **f16 unless `-ctkd/-ctvd` are set** (4 KiB/token);
  - the draft's recurrent-state copies take 600 MiB at n=3.
- Deep decode without MTP falls well below the bytes ceiling: 8.2 tok/s at 241k against ~33. Attention over a long
  quantized cache at 1 query is compute or latency bound, not bandwidth bound, so the K/V-read term above understates
  the cost at very long depth.
