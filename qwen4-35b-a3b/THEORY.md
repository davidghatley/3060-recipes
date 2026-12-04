# Qwen4-35B-A3B on one RTX 3060: theoretical ceilings

Method from [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill)
(`references/ceilings.md`): bytes read per token over measured bandwidth for decode.

## Measured hardware

| What | Value | Source |
|---|---|---|
| RAM read bandwidth | **57.1 GB/s** at 6 threads | `../inkling-2-mini/runs/membw.txt` (`../flint/tools/membw.c`) |
| VRAM bandwidth | **342 GB/s** | device copy, `../qwen35-3d-coder/tools/gpubw.py` |
| Usable VRAM | 12,288 MiB card, 11,954 MiB reported, **10,031 MiB free** at load (the desktop held 1.9 GB on 2026-12-03) | `runs/server-m02-stock-fit-131k.log` |

Not re-measured for this recipe; the values are the ones the other recipes on this box use.

## Model (from the GGUF header, `runs/gguf-info-model.txt`)

- `qwen4exp`, 40 blocks + 1 MTP block. Hidden 2048. 30 Gated DeltaNet blocks (recurrent state, no KV) and 10 Qwen
  Sparse Attention blocks (every 4th; 16 query heads, 2 KV heads × 256, an indexer picks 2048 tokens per step).
- 256 routed experts per block (top-8, expert FFN 512) + 1 shared expert. 4 hyper-connection streams, rank 256.
- N-gram table (`per_layer_token_embd`, 128 × 160,003,584 values, IQ4_NL, **10,987 MiB**, its own file): read at
  block 1 only, 16 rows of 128 values per token (8 heads × bigram and trigram). It is a row lookup, not a matmul.
- UD-Q4_K_M tensor bytes: routed experts **19,216 MiB** in the 40 blocks (480 MiB per block, 1.88 MiB per expert;
  gate/up IQ4_XS, Q4_K or Q5_K, down Q5_K or Q6_K) + 528 MiB in the MTP block; everything else **2,441 MiB** on the
  card (attention and DeltaNet projections Q8_0, LM head Q8_0 515 MiB, token embeddings Q5_K 333 MiB).

## Decode ceiling (single user)

| Part | Bytes/token |
|---|---:|
| Routed experts: 40 blocks × 8/256 × 480 MiB | **0.630 GB** (15.0 MiB per block) |
| Dense weights without the token-embedding lookup: 2,441 − 333 MiB | **2.21 GB** |
| Attention K/V: 10 blocks × 2048 selected tokens × 2 × 512 values, q8_0 | 0.02 GB (does not grow past 2048 tokens of context) |
| Indexer keys at depth d: 10 blocks × 128 values × 2 B (f16) or 1.06 B (q8_0) | 0.36 GB at 131k (q8_0) |

| Placement | RAM bytes @ 57.1 GB/s | VRAM bytes @ 342 GB/s | Ceiling, empty context |
|---|---:|---:|---:|
| Every routed expert in RAM, no cache | 0.630 GB → 11.0 ms | 2.21 GB → 6.5 ms | **57 tok/s** |
| Same with a cache that serves 73% of the expert reads (measured with 4300 MiB, row 6) | 0.170 GB → 3.0 ms | 2.67 GB → 7.8 ms | **93 tok/s** |
| Everything on the card (needs 21.7 GB, does not fit) | 0 | 2.84 GB → 8.3 ms | 120 tok/s |

These are bandwidth ceilings. The stock split measures 26.9 ms per token (37.2 tok/s), so the engine's per-block
overhead (40 blocks, each with a router, two hyper-connection mixes and either a DeltaNet step or sparse attention),
not memory bandwidth, sets the floor on the card side. The practical ceiling is re-derived in RESULTS.md from the runs.

## KV and window

10 blocks keep K/V: 10 × 2 × 256 × 2 values = 10,240 values per token. Measured buffers at 131,072 tokens
(`runs/server-m02-stock-fit-131k.log`, `runs/server-m04-q8kv-cache4600.log`):

| KV type | K/V | Indexer keys | Total |
|---|---:|---:|---:|
| f16 | 2,560 MiB | 640 MiB | 3,200 MiB |
| q8_0 | 1,360 MiB | 340 MiB | 1,700 MiB |

That is 13.6 KB per token at q8_0, so the native 1,048,576-token window would need 13.6 GB of KV alone: it does not fit
on this card. 262k needs 3.4 GB at q8_0.

## VRAM budget at 131k, q8_0 KV

Dense 2,441 + KV 1,700 + compute buffer 984 (ub 1024) = 5,125 MiB. With ~10,000 MiB free that leaves ~4,300–4,600 MiB
for the MoE cache: 22–24% of the routed experts.

## MTP drafter

One extra block that reuses the token embedding and the LM head. Unsloth's guide reports acceptance of about 0.89 at
1 draft token, 0.68 at 2 and 0.48–0.51 at 3 (publisher's figures). With experts in RAM a verify batch of n+1 tokens
reads up to n+1 times the experts, so each extra draft token costs close to a full step on the RAM side; the gain has
to come from the card side (2.2 GB of dense weights read once per batch).
