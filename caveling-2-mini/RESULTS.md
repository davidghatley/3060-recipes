# Caveling-2-Mini results

- GPU: RTX 3060 12 GB. **The desktop held 1.81 GB of it on the day (the base recipe was tuned with ~0.95 GB).**
  CPU: i5-12500, 6 threads. RAM: 62 GiB.
- Model: caveman-so/caveling-2-mini-GGUF @ b95e0fd6, a finetune of thinkingmachines/Inkling-2-Mini that changes only the
  168 attention tensors. Files: `Caveling-2-Mini-NVFP4-attnQ8.gguf` (17.63 GB, attention in Q8_0; sha256 6b146da4…) and
  `Caveling-2-Mini-NVFP4.gguf` (18.23 GB, attention in BF16; sha256 ee853ce2…). Both keep the checkpoint's NVFP4 experts
  (547 MiB per layer, the same as the base file).
- Control: base Inkling-2-Mini with the same NVFP4 experts (`../inkling-2-mini/serve.sh` `INK_QUANT=nvfp4` file).
- Runtime: the base recipe's build, stock llama.cpp master **f6d944f6d**, and its layout (experts of loop-core layers 6–17
  on the GPU, the rest in RAM, q8_0 KV, op offload on, 6 threads).
- Measured 2026-12-03. Raw: `runs/ledger.jsonl`, `runs/effort-*.json`, `runs/codeeval-*.json`, `runs/fit*/`.

## Verdict

- **Fewer tokens for the same answers, measured here.** 20 fixed questions (12 maths with one checkable answer, the 8
  `scripts/codeeval.py` tasks), temperature 1.0, top_p 1.0, seed 42, one run per model:

  | Effort | Model | Correct | Output tokens | Reasoning tokens | Truncated |
  |---|---|---|---|---|---|
  | high | base Inkling NVFP4 | 20/20 | 14941 | 12380 | 0 |
  | high | Caveling attnQ8 | 20/20 | 8349 | 6094 | 0 |
  | low | base Inkling NVFP4 | 20/20 | 6780 | 4436 | 0 |
  | low | Caveling attnQ8 | 20/20 | 5659 | 3678 | 0 |

  That is 44% fewer output tokens at effort high and 17% fewer at low. The publisher's figure at xhigh is 40.7% fewer
  output tokens (model card, vLLM on an RTX PRO 6000). These questions are too easy to test the card's reported accuracy
  loss at low effort.
- **Code eval (temperature 0, effort low): 8/8** (`runs/codeeval-cav-q8-code.json`).
- **Needles: 3/3 in a 23.7k prompt and 3/3 in a 45.9k prompt** at a 48k window.
- **What loads with 1.81 GB of the card taken:** attnQ8 on the base layout at 48k, ubatch 128: 11620 MiB on the card at
  load, 11708 MiB after an 8k prompt.

## Default: attnQ8, base layout, 48k window, ubatch 512 (2026-12-04)

Largest ubatch that loads at 48k with 1.83 GB of the card held by the desktop (`tools/batch-10-ub48k.sh`,
`tools/batch-11-ub48k-top.sh`). Decode does not depend on it; prefill does.

| ubatch at 48k | Prefill 8k, tok/s | Decode, tok/s | Card total, MiB | |
|---:|---:|---:|---:|---|
| 1024, 768 | | | | out of memory at load (1234 MiB compute buffer at 1024) |
| **512** | **355.2** | **28.4** | 11845 | **default** |
| 384 | 281.5 | 28.4 | 11798 | |
| 256 | 221.1 | 28.4 | 11766 | |
| 192 | 180.5 | 28.5 | 11745 | |
| 128 (control, the same day) | 128.0 | 28.5 | 11722 | |

At ubatch 512 (`cav-q8-48k-ub512-deep`):

- Decode after 32k of context: 25.1 tok/s.
- Needles: 3/3 in a 23.7k prompt (336.7 tok/s prefill) and 3/3 in a 45.9k prompt (309.5 tok/s).
- Card total after the 45.9k prompt: 11845 MiB. Server RSS high-water mark: 19254 MiB.

Host load average was 3–5 during these runs (the earlier clean runs required under 1.5); decode read the same 28.4–28.5.

## Speed at ubatch 128 (attnQ8, base layout, 48k), 2026-12-03

Each run started on an idle host (load average under 1.5). `srvtest.py` as in the base recipe: decode = median of 6 capped
coding answers at effort low, prefill = median of 2 cold 8k prompts.

| | Caveling attnQ8 | Base Inkling NVFP4, same config |
|---|---|---|
| Decode, empty context | 28.5 tok/s (four runs: 28.5, 28.5, 28.5, 28.4) | 28.4 tok/s |
| Decode after 32k of context | 25.0 tok/s | not run |
| Prefill, 8k prompt | 130 tok/s (129.6–130.4), 61 s to first token | 129.5 tok/s |
| Prefill, 23.7k / 45.8k needle prompts | 126.8 / 122.7 tok/s | not run |
| Needles | 3/3 at 23.7k, 3/3 at 45.8k | not run |
| VRAM on the card (desktop included) | 11709–11719 MiB | 11710–11720 MiB |
| Server memory peak (cgroup, page cache included) | 19108 MiB | 18794 MiB |

Per token the finetune runs at the base's speed; the saving is in how many tokens it writes. The base recipe's default at
64k with ub 1024 is 32.9 tok/s decode and 568 tok/s prefill (`../inkling-2-mini/RESULTS.md`); that config did not load
on this day.

Earlier speed runs the same day (labels without `clean`) overlapped another session's CPU load of 5–40 and are void.

## What did not load (desktop holding 1.81 GB)

| Config | Result |
|---|---|
| BF16-attention file, base layout, 64k, ub 1024 / 512 / 256 / 128 | CUDA out of memory at load (`runs/fit1-core617/`) |
| BF16-attention file, core 6–16 or 6–15 on the GPU, ub 1024 / 256 | out of memory: the compute buffer grows as core layers move to RAM (984 → 1101 → 1648 MiB at ub 256) (`runs/fit2-core616-615/`) |
| BF16-attention file, base layout, 48k and 32k, ub 128 | out of memory at load (`runs/fit3-probe/`) |
| BF16-attention file, core 6–16, `--no-op-offload`, 64k, ub 256 | loads, 11443 MiB; speed measured on a busy host only |
| attnQ8 file, base layout, 64k, ub 1024 / 512 / 256 / 128 | out of memory at load; ub 128 failed last, after the buffers (`runs/fit4-attnq8-core617/`) |
| attnQ8, 48k, ub 128 + DSpark drafter (Q8_0) | out of memory loading the drafter (374 MiB short) |
| attnQ8, 48k, ub 64 + base Q8_0 image projector | out of memory loading the projector (330 MiB) |

## Not measured yet

- 64k on the base layout with the desktop at ~0.95 GB (the base recipe's condition): `CAV_PROFILE=roomy`.
- DSpark drafter, image input, anything above a 48k window.
- KLD: no higher-precision Caveling file is on disk. The publisher reports 0.00303 (NVFP4) against 0.00913 (Q4_K_M) on
  wikitext-2.
