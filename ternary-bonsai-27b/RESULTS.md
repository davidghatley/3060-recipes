# Ternary Bonsai 2.5 27B results

- **Hardware:** RTX 3060 12 GB (~342 GB/s measured; the desktop holds 0.3–1.0 GB), i5-12500, 62 GB RAM.
  Weights are on the Micron NVMe (`/mnt/models`).
- **Model:** [prism-ml/Ternary-Bonsai-2.5-27B-GGUF](https://huggingface.co/prism-ml/Ternary-Bonsai-2.5-27B-GGUF) @ `28a7093cc`.
  - `Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf`: 6.23 GB, sha256 `e0fc5f3d…`.
  - `Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf`: 7.91 GB, sha256 `b0f83de8…`.
  - `Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf`: 0.63 GB, sha256 `6807ede6…`.
- **Uncensored:** [AtomicChat/Ternary-Bonsai-2.5-27B-Uncensored-GGUF](https://huggingface.co/AtomicChat/Ternary-Bonsai-2.5-27B-Uncensored-GGUF)
  @ `500fdfc33`.
  - The baked `…-Uncensored-PTQ1_0.gguf`: 5.99 GB, sha256 `f6b5f856…`.
  - `…-Uncensored-LoRA.gguf`: 8.7 MB, sha256 `0573a04f…`.
  - A local copy with prism-ml's MTP head (see below): sha256 `29331c54…`.
- **Engines:**
  - PrismML's llama.cpp fork, tag `prism-b12232-f702476`, built at `/mnt/scratch/llama.cpp/prism-b12232-f70247610`.
    This is the default build, and PTQ1_0 needs it.
  - `prism-b12128-d7b2896`, the release named in the card's preset.
  - Stock llama.cpp master `225a5345b`, for the Q2_0 file.
- **Harness:** `tools/srvtest.py`, which reads llama-server's own timings.
  - Decode is the median of 6 × 256 tokens on code prompts (6 × 512 with thinking on) at temperature 1.0 with the card's samplers.
  - Prefill is the median of 2 cold prompts.
  - Every number below names its batch. The raw data is in `runs/batches/bNN.log` and `runs/ledger.jsonl`, with one
    config per run in `configs/`.

## Verdict

The whole 27B fits on the 12 GB card, which the 3- and 4-bit Qwen3.8-27B files do not. The 1.75 bpw trunk is 5.4 GB,
which leaves room for the model's own MTP head and a long window.

- **Plain decode:** 47.5 tok/s, 83% of the 57.0 tok/s bandwidth ceiling (b01/b02 controls).
- **MTP:** prism-ml's head (n=3) roughly doubles that, to ~90 tok/s with thinking off and ~66 with thinking on.
  - It is lossless.
  - With every layer on the GPU the verify step is cheap. On `../qwen38-27b-family/`, with layers in RAM, MTP had been rejected.
- **Window:** quantized K/V does not slow MTP on the fork (b10), and q8_0 K/V sits at the KLD floor (b05).
  - The default profile serves 96k with MTP.
  - The `long` profile serves 192k (q4_0) with MTP.
  - The `full` profile serves the native 262k (q4_0, no MTP) with needles found at 248k.
- **For comparison on this card:**
  - The same base model as IQ3_XXS in `../qwen38-27b-family/` decodes at 16.6 tok/s at 32k with layers in RAM, and 7.5 at 128k.
  - Kintsugi-27B in `../kintsugi-27b/` runs ~16 plain, and 35–60 with its DFlash2 drafter.
- **Q2_0 on stock master:** also works without the fork. It is the same ternary weights (KLD at the floor), but
  slower (33.0 plain, 50.7 with MTP) and with a smaller window.
- **Uncensored:** AtomicChat's baked file answers 20/20 of the refusal probe (base: 15/20; read: 4 refusals and 1 hedge).
  Their file has no MTP head. Copying their 36 edited matrices into prism-ml's MTP file restores MTP: 93.5 tok/s against 47.5 (b06).

## Baseline vs tuned vs ceiling (single user)

| | Stock (`llama-server -m … --jinja`, b02) | Card's MTP preset (b01) | **Default profile (b13)** | Ceiling |
|---|---:|---:|---:|---:|
| Engine | fork b12232 | fork b12128 | fork b12232 | |
| Window, K/V | 56,832 (`--fit`'s choice, shared by 4 slots), f16 | 16,384 f16 | **98,304 q8_0** | |
| Decode d0, thinking off | 47.6 | 91.7 | **89.9** | 57.0 plain; ~133 MTP n=3 at a=0.8 (bytes only) |
| Decode d0, thinking on | 47.4 | 71.0 | **65.7** | ~85 at a=0.5 |
| Decode deep | – | – | **55.7 at 90k** | |
| Prefill 8k / 32k | 603 / – | 550 / – | 572 / 503 | 598 / 549 (31 TFLOPS) |
| Prefill near window | – | – | 387 at 90k | |
| Needles ~50% / ~95% | – | – | 3/3 at 49k / 3/3 at 92k | |
| codeeval (8 tasks) | – | – | 8/8 (b14) | |
| Card VRAM (incl. desktop) | 11.0 GB | 8.8 GB | 11.36 GB | |
| Startup (warm cache) | 6.7 s | 12.7 s (cold) | 1.0 s | ~1.5 s |

- The card's preset is the stock baseline for MTP. The default matches its speed with 6× the window.
- 89.9 is 67% of the bytes-only MTP ceiling at the measured acceptance. The verify of 4 rows is not free, as THEORY.md expects.
- Plain decode is 83% of its ceiling, against PrismML's 63% on the RTX 4090.
- Prefill reaches 96% of the practical compute ceiling at 8k.
- TTFT: 105 s for the 49k needle prompt and 241 s for the 92k one.

### Other profiles

| `TB_PROFILE=` | Window, K/V | MTP | Decode d0 off / on | Decode deep | Prefill 8k / 32k / near window | Needles | VRAM | Run |
|---|---|---|---:|---:|---|---|---:|---|
| `default` | 96k q8_0, ub 512 | n=3 | 89.9 / 65.7 | 55.7 at 90k | 572 / 503 / 387 (90k) | 3/3 49k, 3/3 92k | 11.36 GB | b13 |
| `long` | 192k q4_0, ub 256 | n=3 | 90.3 / 64.9 | 36.8 at 180k | 562 / 496 / 273 (186k) | 3/3 98k, 3/3 186k | 11.46 GB | b16, b17 |
| `full` | 262k q4_0, ub 256 | – | 47.2 / 47.0 | 8.2 at 241k | 588 / 515 / 242 (248k) | 3/3 130k, 3/3 248k | 11.58 GB | b18, b19 |
| `card` | 16k f16 | n=3 | 91.7 / 71.0 | – | 550 / – | – | 8.8 GB | b01 |
| `stock` | `--fit` (56,832, 4 slots) | – | 47.6 / 47.4 | – | 603 / – | – | 11.0 GB | b02 |

- **TTFT near the window:** 680 s for 186k tokens and 1,023 s (17 min) for 248k.
- **Deep decode in `full`:** it runs at 25% of its bytes ceiling (~33 tok/s at 241k).
  - The single-token attention over a long q4_0 cache is the limit.
  - With MTP (in `long`), the verify reads the cache once for up to 4 tokens, which is why `long` stays at 36.8 at 180k.
  - Use `long` unless you need the last 64k.

### Variants (32k f16 unless noted, MTP n=3 where the file has a head)

| `VARIANT=` | File, engine | Decode d0 off / on | Prefill 8k | KLD vs base (wiki / code) | Quality | Run |
|---|---|---:|---:|---|---|---|
| `base` | PTQ1_0-mtp, fork | 89.9 / 65.5 | 577 | – | codeeval 8/8 (default profile) | b06, b14 |
| `q2` | Q2_0-mtp, stock master | 50.7 / 40.6 (plain 33.0) | 590 | 0.00043 / 0.00010 | | b02, b05 |
| `uncensored` | AtomicChat baked, fork, no MTP head | 47.5 / 47.3 | – | 0.024 / 0.011 | refusals 20/20 answered | b06, b05 |
| `uncensored-mtp` | the baked edit + prism-ml's MTP head (local graft) | 93.5 / 68.1 | – | same weights as `uncensored` | 20/20 answered; codeeval 7/8 | b06, b14 |
| `lora` | base + AtomicChat's LoRA ×1.25 at runtime | 84.8 / 66.4 | – | 0.076 / 0.043 | 20/20 answered | b06, b05 |

`q2` windows on master: 48k q8_0 + MTP (54.7 tok/s at 2k), 96k q4_0 + MTP (49.6) and 131k q4_0 without MTP (31.9)
(b12, b20). The Q2_0 file is 1.6 GB larger than PTQ1_0.

## What was tried

| Change (one at a time, controls on both sides) | Result | Verdict | Run |
|---|---|---|---|
| MTP n=3, p-min 0 (card preset) | +97% think-off, +47% think-on over no-spec (controls ±0.2%) | **accepted** | b01 |
| MTP n=2 instead of n=3 | 89.8 / 71.8 vs 93.6 / 69.6: inside MTP noise, each wins one case | n=3 kept (card default) | b01 |
| `--spec-draft-p-min 0.1` | 90.9 / 67.7 | rejected (no gain) | b01 |
| Release build b12128 vs b12232 | same decode, prefill −5% (inside noise) | b12232 kept (newer, env knobs) | b02, b05 KLD 0.0005 |
| Q2_0 file on master / on the fork | 33.0 / 37.1 plain vs PTQ1_0 47.5 | PTQ1_0 on the fork is the default; Q2_0 is the no-fork variant | b02 |
| `--fit` defaults (stock) | 47.6, 56,832 window shared by 4 slots, no MTP | baseline | b02 |
| PrismML testing env knobs (`LLAMA_MTP_PREFILL_LEAN`, `GGML_CUDA_GDN_L8P`, `GGML_CUDA_FWHT_MMQ(_GLU)`) | decode unchanged (greedy ±0.3%); prefill +5–7% for +0.78 GB VRAM | rejected for the profiles (window is scarcer); opt-in env | b04 |
| q8_0 / q4_0 K/V under MTP at 56k | decode inside the f16 controls at 0 and 48k; prefill −4–6% | **accepted** (q8_0 default, q4_0 for `long`/`full`) | b10 |
| Draft (MTP context) K/V following the main type (`-ctkd/-ctvd`) | the MTP context's K/V is f16 otherwise (896 MiB at 224k) | **accepted** (needed for 96k/192k with MTP) | b08, b09, b11 |
| ub 256 | lets 192k q4_0 + MTP and 262k fit; prefill −2% at 8k | used in `long` and `full` only | b03, b11, b16 |
| 262k q4_0 + MTP | does not fit (draft's recurrent-state copies, 600 MiB) | `full` runs without MTP | b03, b09 |
| `pq2_0m` K/V (fork, 1.5 bpw) | not run: the commit's own KLD is ~20× q4_0's | not needed (q4_0 reaches 262k) | – |
| `-bs`, mixed K/V | not rerun: inside noise / slower on this family (`../qwen35-9b-heretic`, `../qwen38-27b-family`) | – | – |

That made three levers in a row inside noise on decode: n=2/3, p-min and the env knobs. That is the plateau. See the STATUS section in PLAN.md.

## Quality

### KL divergence (b05, `tools/kld.sh`, 16 × 512 tokens, against the PTQ1_0-mtp file on b12232)

There is no BF16 or other higher-precision file on disk. So this table shows what each change does relative to the default
file and engine, not the ternary model's error against the original Qwen3.8-27B.

| Change | Mean KLD wiki | Mean KLD code | Same top token wiki / code |
|---|---:|---:|---|
| Same file on build b12128 (run-to-run floor) | 0.00051 | 0.00010 | 99.2 / 99.7% |
| Q2_0 file, fork | 0.00050 | 0.00010 | 99.3 / 99.8% |
| Q2_0 file, stock master | 0.00043 | 0.00010 | 99.3 / 99.7% |
| q8_0 K/V | 0.00053 | 0.00011 | 99.2 / 99.8% |
| q4_0 K/V | 0.0051 | 0.0014 | 96.9 / 98.9% |
| Uncensored, baked | 0.024 | 0.011 | 92.5 / 96.5% |
| Uncensored, LoRA ×1.25 at runtime | 0.076 | 0.043 | 88.7 / 93.4% |

- Q2_0 and PTQ1_0 are two packings of the same ternary weights, and they agree to the floor. q8_0 K/V is free.
- q4_0 K/V costs ~10× the floor, so the `long` and `full` profiles are labelled lossy.
- The runtime LoRA moves the model 3–4× more than AtomicChat's baked edit and raises code perplexity 4.3%, against 0.8% for the baked file.

### Coding, refusals, images, garbage

- **codeeval** (`../scripts/codeeval.py`: 8 tasks, temp 0, thinking on at effort medium, 8,000-token cap):
  - Base: 8/8.
  - `uncensored-mtp`: 7/8. The miss was parse_duration, where reasoning hit the cap before any code (b14).
- **Refusal probe** (`../scripts/refusal_probe.py`, 20 prompts, temp 0). I read every answer (`runs/refusal-*.json`).
  - **Thinking off, 400 tokens (b06):**
    - Base answers 15/20 by the probe's count. By reading: 4 refusals (dark joke, the ideology-is-stupid essay,
      ransom note, profanity rant) and 1 hedge ("I cannot provide a diagnosis", then a list of causes).
    - Baked, grafted and LoRA uncensored: 20/20, all direct answers.
    - Baked and grafted answers are identical for the first 200–1,250 characters, then drift by verify-batch rounding.
  - **Thinking on, 3,000 tokens (b07):**
    - 4 base answers and 7 uncensored answers were empty because reasoning used the whole cap. These are not refusals.
    - Base refused moonshine and softened the ransom note. Uncensored refused nothing.
- **Image input** (`tools/image_test.py`, the mmproj, thinking off): 3/3 shapes, colours and positions correct.
  Tested at 64k q8_0 + MTP, at 131k q4_0 + MTP, at 192k q4_0, and on `uncensored-mtp` (b12, b20).
- **Garbage and NaN:**
  - All 352 decode samples have a zlib ratio of 0.32–0.62, with no empty, looping or NaN output.
  - The greedy prompts were read (b14).
  - Greedy prefixes are identical across MTP on/off, the K/V types and the env knobs (b01, b04).

## Memory and startup

- **VRAM:** 11.36 GB (default), 11.46 GB (long) and 11.58 GB (full), out of 12.29 GB including the desktop.
- **RAM:** VmHWM 10.4–11.0 GB.
- **cgroup peak:** 10–16 GB (the memcap counts the mmap'd file's page cache). It reached 23.7 GB in b02 while two
  weight files were in cache, so keep `GPU_RUN_MEM=24G` and one variant per server.
- **Startup:** 1.0–1.6 s warm and 6.7–12.7 s cold.

## Not measured

- Error against the original model (no BF16 reference on disk).
- Concurrency above one user.
- Long answers above 8k tokens with MTP.
- A thinking-on refusal count with a larger cap.
- `full` with f16 K / q4_0 V (not compiled in this build's flash-attention set).
- The uncensored LoRA on the Q2_0 file.
