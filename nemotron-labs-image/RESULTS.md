# Nemotron-Labs-Image-30B-A3B results

- GPU: RTX 3060 12 GB (sm_86), ~1 GB of it held by the desktop and an idle ComfyUI (220 MiB CUDA context that its
  `/free` does not release, so 10,965 MiB is the most a job can get). CPU: i5-12500, 6 threads. RAM: 62 GiB.
  Measured bandwidth: 342 GB/s VRAM, 57.1 GB/s RAM (`THEORY.md`).
- Model: nvidia/Nemotron-Labs-Image-30B-A3B @ d7c2ba6a: an autoregressive text-to-image model. A 30B MoE (3B active;
  52 blocks: 23 Mamba-2, 23 MoE with 128 routed experts top-6 plus a shared expert, 6 attention) writes a grid of
  visual codes from a 196,560-entry codebook, row by row. NVIDIA's L24SQ ViT decoder turns the codes into pixels.
  1024×1024 = 4,176 generated tokens.
- Weights: AtomicChat/Nemotron-Labs-Image-30B-A3B-GGUF @ f0d9baa3, `Nemotron-Labs-Image-30B-A3B-Q4_K_M.gguf`
  (sha256 3ff36f96…, 25.4 GB; mostly Q5_0 and Q8_0 because 2688 and 1856 do not fit K-quant blocks; routed experts
  21.26 GiB, `runs/gguf-info-q4km.txt`). Decoder: NVIDIA's `Nemotron-Labs-Image-Tokenizer/model.safetensors` and
  remote code from the same pinned NVIDIA revision.
- Runtime: `/mnt/scratch/llama.cpp/master-b671865c7` = stock llama.cpp **b671865c7**, AtomicChat's tested revision,
  CUDA build. AtomicChat's patch only changes the converter, so no runtime patch is needed. Decoder env:
  `/mnt/scratch/envs/nemotron-image` (torch 2.11.0+cu128, transformers 5.23.0; `runs/env-nemotron-image-freeze.txt`).
- Measured 2026-11-28 and 2026-11-29. Speed rows are llama-server's own timings, read by `tools/nli.py gen`.
  - Tuning metric: the median of 6 capped samples (apples@1024×1024, seeds 1–6, the first 1,200 generated tokens
    after a 400-token warm-up). Each candidate ran between two controls in one GPU-lock hold.
  - Qualification: full images, decoded and inspected.
  - Raw data: `runs/ledger.jsonl`, `runs/batches/*.log`, `runs/server-*.log`, `runs/images/`. `python3 -I
    tools/summ.py <label>` prints the medians.
  - Another recipe session shared the GPU queue. Two b04 runs that overlapped its CPU load (load average 16) are
    void and were rerun after `tools/run.sh` gained a quiet-host wait.

## Verdict

- **Ships: `serve.sh` default.** Every routed expert stays in RAM. A **7000 MiB MoE cache** keeps the hot experts on
  the card, and **`--backend-sampling`** draws from the 327,680 logits on the GPU (`configs/09-tuned.json`).
- **Speed against stock `--fit`:** 68.69 tok/s and **61.5 s per 1024×1024 image** (median of 8 prompts), against
  38.70 tok/s and 108.6 s: **1.77×**. Decoding the tokens to pixels takes 0.23 s more on the GPU.
- **Quality:** 8/8 prompts gave valid grids at 1024×1024 and 2/2 at 1248×832. One stray word on a sign and one
  broken poster layout (below).
- **The model card's own line (`-ngl 99 -c 6144 -np 1`) does not load on 12 GB.** `--fit` aborts because `-ngl`
  is given, then a 23,676 MiB CUDA buffer fails to allocate (`runs/server-s00-card-line.log`, PLAN 21:35). The baseline is
  the same line without `-ngl`, so `--fit` picks the split.
- **Fixed expert layers on the GPU do not fit.** `--n-cpu-moe 36` (8 MoE layers, 7.6 GiB, on the card) runs out of
  memory on the 1,114 MiB compute buffer (PLAN b03). With every expert in RAM and no cache, decode is 32.31 tok/s,
  below `--fit`.
- **The MoE cache is the main lever: +70 %** (65.68 vs 38.38/38.62, PLAN b03).
  - Speed by cache size, without `-bs`: 4000 MiB 61.64, 5000 64.47, 6000 65.5–66.0, 7000 67.22, 7500 65.96
    (b04–b05). The rise flattens past 6000 MiB.
  - With `-bs`, 7000 MiB beat 6000 a second time (75.39 vs 74.33/74.37, b08), so 7000 ships.
  - cpu-share (the share of misses computed on the CPU) 0.95 stays: 0.8 gave 63.52, and 1.0 gave 42.74 (b06).
- **`--backend-sampling` adds +13 %** (74.37 vs 65.82/65.78, b07). Sampling from all 327,680 logits on the CPU cost
  ~1.7 ms per token.
- **No gain from:**
  - `-t 12` (60.37), `-t 5` (73.88), `-t 8` (73.79): 6 threads stays;
  - ub 256 (65.87, the same);
  - `--load-mode none` (+1.4 %, rejected because it lifts the cgroup peak to 40.8 GB, near the 44 GB cap).
- **Several images at once:** `-np 4` gives **127.0 tok/s aggregate** (32.5 per stream) and `-np 2` gives 99.1
  (51.2 each), on capped samples (b09). That is 1.65× more images per hour for four at a time, at 2.4× the
  latency for each one. Full images at `-np 4` were not run, so this is not a shipped profile.
- **Decoder: 0.228 s per 1024² image** on the GPU in bf16 with the encoder dropped (756 MiB peak). Loading takes
  2.7 s. On the CPU in fp32 it takes 8.1 s.

## Single image, tuned default vs stock

| 1024×1024 unless noted | Stock `--fit` (config 01) | **Tuned (config 09, `./serve.sh`)** | Source |
|---|---:|---:|---|
| Decode | 38.70 tok/s (3 prompts, seed 42) | **68.69 tok/s** (median of 8 prompts, 65.87–73.70) | b10 q10-stock / b09 q09-tuned |
| Wall per image (generation) | 108.6 s | **61.5 s** (57.4–64.1) | same |
| 1248×832 (4,123 tokens) | not run | 70.75 / 73.64 tok/s, 59.3 / 56.7 s | b09 q09-tuned-1248 |
| Capped tuning sample (1,200 tokens) | 38.38 / 38.62 | 75.39 (b08), 76.83 (b09 c09-ctl) | b03, b08, b09 |
| TTFT (85-token prompt) | 0.74 s | 0.69–0.73 s warm, 1.32–1.35 s for the first request on a fresh server | b09, b10 |
| Decoder (GPU, bf16, decoder half) | — | 0.228 s per image + 2.7 s load, 756 MiB | b09 q09-decode, d01 |
| Server ready (warm page cache) | 11 s | 2–3 s (17–25 s when the file is cold or right after another job) | b09/b10 logs |
| Server VRAM | 9,778 MiB | 10,250 MiB (card total 11,219 with desktop) | mem-img rows |
| RSS high-water / cgroup peak incl. page cache | 24.7 GB / 8.0–17.6 GB | 25.1 GB / 24.3 GB | mem-img rows |
| `generate.sh`, 2 images, end to end inside one lock hold | — | 67.71 / 68.14 tok/s, 63.0 / 62.0 s each; decoded on the GPU | runs/generate-test.log |

## Tuning ladder (capped sample, median of 6, tok/s)

| Step | Config | Candidate | Controls | Verdict |
|---|---|---:|---|---|
| baseline | 01 stock `--fit` | 38.38 / 38.62 | — | b03 |
| card line | 00 `-ngl 99` | does not load | — | b01 |
| placement | 02 `--cpu-moe` | 32.31 | 38.38 / 38.62 | rejected |
| placement | 03 `--n-cpu-moe 36` | OOM | — | rejected |
| MoE cache | 04 cpu-moe + cache 6000 | **65.68** | 38.38 / 38.62 | **accepted (+70 %)** |
| cache size | 05 cache 7500 | 65.96 | 65.85 / 65.95 | noise |
| cache size | 05 cache 4000 / 5000 / 7000 | 61.64 / 64.47 / 67.22 | 65.47 / 65.88 | 7000 +2.0 % |
| cpu-share | 06 0.8 / 1.0 | 63.52 / 42.74 | 65.98 / 66.01 | rejected |
| load mode | 06 `--load-mode none` | 66.90 | 65.98 / 66.01 | rejected (+1.4 %, +16 GB cgroup peak) |
| sampling | 07 `-bs` | **74.37** | 65.82 / 65.78 | **accepted (+13 %)** |
| threads | 07 `-t 12` | 60.37 | 65.82 / 65.78 | rejected |
| ubatch | 07 ub 256 | 65.87 | 65.82 / 65.78 | no change |
| cache size | 08 cache 7000 + `-bs` | **75.39** | 74.33 / 74.37 | **accepted (+1.4 %, second time)** |
| threads | 08 `-t 5` / `-t 8` | 73.88 / 73.79 | 74.33 / 74.37 | rejected |
| parallel | 09 `-np 2` / `-np 4` | 99.09 / 126.97 aggregate | 76.83 (one stream) | throughput only, not shipped |

The last two accepted gains were +2.0 % and +1.4 %, and the next cache step gave +0.2 %. That is the plateau, so
tuning stopped (PLAN 11:57). THEORY.md has the practical ceiling: the full-image step is 14.6 ms, and an 85 % hit
rate gives a bandwidth floor of 11.5 ms.

## Quality

Every image is under `runs/images/<run>/` with its tokens and a `.txt` holding the prompt, size, seed and sampling.
The fixed prompt set is `prompts/set.json`. Sampling is the card's throughout: temperature 0.9, top-p 1.0, top-k
off, min-p 0, no penalties. **Drift against the BF16 model is not measured.** No BF16 run fits here, and AtomicChat
publishes no KLD.

| Image (seed 42) | Looked at | Defects |
|---|---|---|
| fox 1024² (tuned) | red fox, snowy pines, dawn light | none seen; frosty grey patch on the flank |
| sign 1024² (tuned) | bakery, green door, red letters | **text reads "FRESH BREAD AD / DAILY"** (extra "AD", second line) |
| poster 1024² (tuned) | "OPEN SOURCE", white on blue, yellow star | an unasked beige band at the bottom |
| apples 1024² (tuned) | exactly five green apples in a row on marble | side view, not the top view asked for |
| stack 1024² (tuned) | blue cube on red sphere, yellow cone left, green cylinder right | cube overlaps the cone; layout correct |
| portrait 1024² (tuned) | elderly fisherman, grey beard, navy knit cap, window light | none seen |
| headphones 1024² (tuned) | matte black over-ear on white, soft shadow | a made-up logo glyph on the cup |
| kite 1024² (tuned) | two children, orange fish kite, beach at sunset | one child half turned, not fully "from behind" |
| fox 1248×832 (tuned) | fox on a forest path, dawn | none seen |
| poster 1248×832 (tuned) | "OPEN SOURCE" | **broken layout**: a white panel with a diagonal cut inside the poster, star sitting on the text |
| fox / sign / portrait 1024² (stock) | all three on prompt | stock fox: stray orange marks on a trunk; stock sign spelled right but the door is not visible; s43 (s02): made-up CJK-like signs |
| lighthouse s7 / s8 (`generate.sh`) | lighthouse, rocks, sailboat | reads as an oil painting, not watercolour; s8 has an odd thatched boat in the foreground |

**Determinism and tuned vs stock** (token streams compared in `token_ids`, PLAN 13:05):
- On a fresh server with the same config, a seed reproduces the image.
  - q09 fox seed 42 twice: all 4,176 tokens identical.
  - Stock seed 42 on two days: identical.
  - The cache-6000 controls across three holds: identical.
- One exception: two runs with the same flags 40 min apart (c08-cache7000 and c09-ctl) diverge at token 15–17 for
  all six seeds. The cause was not found, so do not rely on a seed across restarts.
- **Tuned and stock give different images for the same seed.** Every change of placement, cache size or sampler
  moves the logits slightly, because the float sums change. At temperature 0.9 over 196k codes, the first visual
  token (position 15, right after the size header) then differs, and from there the picture is a different sample.
  ub 256, `-t 12` and load-mode none kept the stream. On the 3 prompts compared, quality is at the same level: the
  stock sign spells the text right where the tuned one does not, and the tuned fox is cleaner. No score was
  computed: 3 pairs of single samples cannot rank the configs.

## Limits

- **Sizes:** use the card's sizes (1024×1024, 1184×880, 1248×832, 880×1184). At 512×512 the model wrote wrong size
  headers (`width=5124`) and ragged rows: 0/6 valid (b01). `tools/nli.py` checks every grid and refuses to decode a
  broken one.
- **Reproducibility:** a seed gives the same image only on the same build and config (above).
- **Memory:** 10.25 GB of VRAM while serving, so the card is not shared during an image. RAM: 25 GB resident.
  `GPU_RUN_MEM=44G` is needed because the cap counts page cache.
- **Throughput:** one image at a time is the shipped path. `-np 4` gives more images per hour but was only measured
  on capped samples.
- **Licence:** NVIDIA OneWay Noncommercial License (README).
