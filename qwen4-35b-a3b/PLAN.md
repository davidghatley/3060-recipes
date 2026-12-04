# qwen4-35b-a3b: experiment log

Qwen4-35B-A3B (35B MoE with 3B active, 256 experts top-8 + 1 shared, 40 layers: 30 Gated DeltaNet + 10 Qwen Sparse
Attention, a 20B-value n-gram embedding table read at layer 2, a 2B MTP head, 1M-token window, Apache-2.0) as Unsloth's
UD-Q4_K_M GGUF (unsloth/Qwen4-35B-A3B-GGUF @ 3ef64303). Engine: stock ggml-org/llama.cpp master @ 59b716523
(build `master-59b716523`; Qwen4 support is #33626, the external table flag `--ple` is #31185). Test port 8112.
Every row: config in `configs/`, raw data in `runs/` (server logs `runs/server-<label>.log`, measurements
`runs/ledger.jsonl`, batch logs `runs/batches/*.log`, llama-bench `runs/bench/`).
A/B rule: control / candidate / control in one GPU-lock hold, medians of 6 capped coding answers (thinking off:
`chat_template_kwargs.enable_thinking false`), one change per config. Ceilings: `THEORY.md`.

## Targets and constraints
- Single user. Decode tok/s at empty context and deep in the window; prefill at ~8k / ~32k / near the served window;
  TTFT; startup; VRAM and RAM peak.
- Window: as large as fits and stays stable. Only 10 of the 40 layers keep K/V (2 KV heads × 256), so the cache is small.
- Memory: 12 GB card (desktop holds ~1–1.8 GB), gpu_run cap 44G (page cache counts; experts are read from RAM).
- Quality: needles 3/3 at ~50% and ~95% of the served window, `scripts/codeeval.py`, output read for loops or garbage.
  No higher-precision file is on disk (Q8_0 is 60 GB), so quant drift is not measured.

## Disk (2026-12-03)
`/mnt/models` had 9.5 GB free; the files need 36.1 GB. Moved aside to `/mnt/work/models/llm-moved-aside-20261203/`
(SATA SSD), byte totals compared, symlinks left at the old paths: `nemotron-labs-image/atomicchat` (24 G, the
Nemotron-Labs-Image default weights: that recipe now loads from the SATA drive), `inkling-2-mini/kld` (4.6 G),
`qwen3.5-4b-3d-coder/base-ref` (2.9 G), `qwen3.5-4b-3d-coder/dflash-hf` (1.2 G).

## Rejected elsewhere (not rerun without a new reason)
From `../maxwell-v1-flash/PLAN.md` and `../raon-1-mini/PLAN.md` (experts in RAM + MoE cache on this card):
- Static expert layers next to a MoE cache of the same VRAM (−9% on Maxwell).
- Thread counts (6 won on this CPU in flint, inkling-2-mini, maxwell).
- A long draft (n 7) with experts in RAM: the verify batch reads the union of the drafts' experts (−38% on Raon).

## Log

| # | When | Change | Test | Control | Candidate | Verdict |
|---|---|---|---|---|---|---|
| — | 2026-12-03 22:14 | GGUF header and tensor bytes (`runs/gguf-info-model.txt`) | info | | 41 blocks (40 + the MTP block), routed experts 19,744 MiB (19,216 MiB without the MTP block's), dense weights 2,441 MiB on the card, table 10,987 MiB IQ4_NL in its own file | THEORY.md |
| 0 | 2026-12-03 22:15 | Unsloth's guide line (`configs/00-guide-line.json`, `m00-guide-line`): `--load-mode mmap --lazy-mode on -ot per_layer_token_embd=CPU`, card samplers, no placement flags | load | | **does not load on 12 GB**: any `-ot` turns `--fit` off (`tensor_buft_overrides already set by user, abort`), so every layer goes to the card: `allocating 21657.78 MiB on device 0: cudaMalloc failed` | not a baseline. The guide's hardware table starts at 24 GB for 4-bit |
| 1 | 2026-12-03 22:16 | same without the `-ot` (`configs/01-stock-fit.json`, `m01-stock-fit`): `--fit` picks the split and the window | speed | | loads in 8 s (page cache warm), 10.77 GB on the card, **window 4096** (`--fit`'s minimum), first answer 39.5 tok/s; the 8k prompt is refused (`exceeds the available context size`) | the table stays off the card without the `-ot` (host model 11.3 GB with all layers on the card). Window too small to compare |
| 2 | 2026-12-03 22:16 | `-c 131072` on top (`configs/02-stock-fit-131k.json`, `m02-stock-fit-131k`): `--fit` keeps 6 of 41 layers' experts on the card, f16 KV 2,560 MiB + indexer keys 640 MiB, ub 512 | speed | | decode **37.2** (36.7–37.4), prefill 8k **376.3** (TTFT 21.4 s), 11.0 GB on the card, RSS 24.2 GB | **stock baseline**. Controls in b01: 37.2 / 37.2 / 37.4, prefill 382.1 / 387.0 / 384.7 |
| 3 | 2026-12-03 22:30 | every routed expert in RAM (`--cpu-moe`) + MoE cache 3400 MiB, ub 1024, `-fa on`, f16 KV, table off the card with `-ot` (`configs/03-cpumoe-cache3400.json`, `runs/batches/b01-cache.log`) | speed | 37.2 / 37.2 | loads at 11.78 GB, then **CUDA out of memory on the first 8k prompt** | rejected: f16 KV at 131k (3.2 GB with the indexer) leaves no headroom at ub 1024 |
| 4 | 2026-12-03 22:32 | q8_0 KV (1,360 + 340 MiB), cache 4600 MiB (`configs/04-q8kv-cache4600.json`) | speed | 37.2 / 37.4; pp 387.0 / 384.7 | decode **40.3** (38.5–43.5), **+8%**; prefill **624.2**, **+62%**; peak 11.88 GB. Cache log: 84% hit rate at decode, every miss uploaded to the card (138 GB uploaded in the run) | accept as the new base, with the cache cut to 4300 for headroom (05). The uploads on misses are the next lever (`--moe-cache-cpu-share`) |
| 5 | 2026-12-03 22:36 | cache 4600 → 4300 MiB (`configs/05-q8kv-cache4300.json`, `runs/batches/b02-cpushare.log`) | speed | | decode **40.4** (37.3–42.2), prefill 613.5; 11.58 GB; repeats `m05-ctl-b` 38.5, `m05-ctl-c` 39.6 (prefill 620.2 / 619.1) | base for b02. Hit rate 81–83% at decode, 88k–105k misses uploaded (101–168 GB per run) |
| 6 | 2026-12-03 22:37 | `--moe-cache-cpu-share 0.95` (`configs/06-cpushare95.json`): once the cache is full, 95% of the misses are computed on the CPU from RAM instead of uploaded | speed | 40.4 / 38.5; pp 613.5 / 620.2 | decode **49.9** (46.3–51.4), **+24%** over the better control; prefill 617.0 (same); 11.59 GB. Hit rate 73% (the cache turns over less), uploads 18 GB instead of 101–168 GB | **accept** (new best). An upload moves a whole 1.9 MiB expert over PCIe to use it once; the CPU reads the same bytes from RAM at 57 GB/s |
| 7 | 2026-12-03 22:40 | `--moe-cache-cpu-share 0.50` (`configs/07-cpushare50.json`) | speed | 38.5 / 39.6 | decode **44.3** (41.5–44.7), +12% | between 0 and 0.95, as expected: rejected for 0.95 |
| 8 | 2026-12-03 22:44 | `--moe-cache-cpu-share 1.0` (`configs/08-cpushare100.json`, `runs/batches/b03-share-mtp.log`) | speed | 49.8 / 49.4; pp 601.7 / 621.8 | decode **39.8** (37.8–40.4), **−20%** | rejected: with no uploads at all the cache keeps whatever filled it first and never follows the prompt |
| 9, 10 | 2026-12-03 22:46 | MTP drafter (`--spec-type draft-mtp`), 2 and 1 draft tokens, cache still 4300 (`configs/09-mtp-n2.json`, `10-mtp-n1.json`) | load | 49.4 / 49.9 / 50.0 | **did not start**: the MTP context wants its own KV (256 + 64 MiB) and a 571 MiB compute buffer at ub 1024; `cudaMalloc failed` | serve.sh now passes `--spec-draft-n-ubatch 64`; rerun with cache 3800 in b04 |
| 11 | 2026-12-03 22:51 | MTP drafter, 2 draft tokens, MTP context ubatch 64, cache 4300 → 3800 MiB (`configs/11-mtp-n2-cache3800.json`, `runs/batches/b04-mtp.log`). Two things change together because the drafter does not fit beside the 4300 MiB cache | speed | 06: 49.7 / 49.1; pp 618.4 / 619.8 | decode **63.3** (56.1–66.4), **+27%** over the better control; acceptance 0.73 (908 of 1,240 drafted); prefill **463.0 (−25%)**; 11.70 GB | **accept** as the default; 06 stays as the `nospec` profile for long prompts. The MTP context also processes the prompt, which is the prefill cost |
| 12 | 2026-12-03 22:53 | draft length 2 → 1 (`configs/12-mtp-n1-cache3800.json`) | speed | 49.1 / 49.5 | decode **62.3** (54.3–65.0), acceptance 0.92 (694 of 755); prefill 460.8 | noise against n 2 (−1.6%); n 2 kept (Unsloth's recommended depth) |
| 13 | 2026-12-03 22:57 | draft length 2 → 3 (`configs/13-mtp-n3.json`, `runs/batches/b05-n3-deep.log`) | speed | 11 repeats `m11-ctl-b` / `-c`: 59.4 / 61.4; pp 458.8 / 446.6 | decode **56.3** (47.6–61.2), **−5%** against the lower control | rejected. The default's three runs read 63.3 / 59.4 / 61.4: median **61.4** |
| Q | 2026-12-03 22:59 | default at depth and needles (`q11-deep32k-needles`) | deep | stock at 32k (`d02-stock-32k`): **35.7** (35.7–35.9) | decode at 32k **54.9** (44.9–58.5), **+54%**; needles **3/3 exact at 64.4k and 124.5k** (prefill 440.9 / 431.7, 288 s to first token at 124.5k); peak 11.77 GB, RSS 29.4 GB | **pass**. Prefill hardly falls with depth: the sparse attention reads 2048 selected tokens however long the prompt is |
| Q | 2026-12-03 23:11 | code eval on the default (`runs/batches/b06-qual.log`, `runs/codeeval-q11-code-think.json`, `runs/codeeval-q11-code-nothink.json`) | code | | thinking on (`reasoning_effort: low`) **8/8**; thinking off (`enable_thinking: false`) **7/8** (`matrix_spiral` fails with an IndexError) | pass. Two ways of switching thinking off fail with a template error: `--reasoning off` on the server with a request that sends `reasoning_effort`, and `reasoning_effort: off` in `chat_template_kwargs` (the server sets `enable_thinking` true). `enable_thinking: false` per request works |
| Q | 2026-12-03 23:13 | prefill at 32k: default, `nospec`, stock (`q11-pp32k`, `q06-pp32k`, `d02-stock-pp32k`) | pp | stock **375.8** (85 s) | default **430.2** (74–75 s); `nospec` **591.7** (54–55 s) | the MTP context costs 27% of prefill at 32k |
| Q | 2026-12-03 23:20 | default at 120k of context (`q11-deep120k`) | deep | | decode **42.5** (35.6–45.6), acceptance 0.69; peak 11.74 GB | pass |
| 14, 15 | 2026-12-04 08:20 | OpenMP threads sleep instead of spinning: `OMP_WAIT_POLICY=passive` and `GOMP_SPINCOUNT=0` in the server environment (`configs/14-omp-passive.json`, `15-gomp-spin0.json`, `runs/batches/b07-omp.log`). Lead from Rui Carmo (@rcarmo), who reported 64% less CPU time with reduced OpenMP spinning on his 3060 | speed | default `m11-ctl-d` / `-e` / `-f`: 63.6 / 61.2 / 64.4; server CPU time over the run 228 / 261 / 208 s | passive: decode **58.3** (53.8–61.7), CPU **120 s**; spincount 0: **58.9** (50.8–63.2), CPU **107 s**; prefill unchanged (460.9 / 460.2) | **opt-in (`QW_OMP_PASSIVE=1`), not the default**: about half the CPU time (−48% to −54% against the mean control) for 4–9% less decode. Worth setting on a shared or thermally limited host. CPU time is the whole run (load, 2 prefills, 7 answers), not per request. Intermediate spin counts not tried |
| R1 | 2026-12-04 10:07–10:31 | Less system RAM, simulated: default profile under a page-cache-counting cap (`tools/batches/b08.sh`, `b09.sh`). Prompted by 32 GB owners reporting full RAM and crashes | speed | control at 44 GB: 62.3 / 434.6, peak 26.6 GB | b08 void (weights already cached under another cgroup, caps never bound). b09 with the files evicted first: 26 GB **63.1 / 432.9**; 22 GB **46.5 / 304.3**; 18 GB **19.2 / 224.1**; 14 GB **20.9 / 67.4**; nothing killed | README gains "What you need" and "If it does not fit". A real 32 GB machine, swap and long prompts under a cap are untested |

## STATUS (2026-12-03)

| Metric | Stock `--fit`, 131k | Best (`serve.sh` default) | Bandwidth ceiling |
|---|---:|---:|---:|
| Decode, empty context | 37.2 | **61.4** (three runs 59.4–63.3) | 120 with everything on the card and no drafter (does not fit) |
| Decode at 32k | 35.7 | **54.9** | |
| Prefill 8k | 376.3 | 458.8 (`nospec` 617.0) | |

What limits further gains: VRAM. The desktop held 1.9 GB of the card during these runs, which left 3800 MiB for the
MoE cache next to the drafter (20% of the experts, 73% hit rate at decode). Remaining levers, not run:
1. ubatch 512 or 2048 (trades compute buffer against cache, and prefill against decode).
2. A 64k profile: q8_0 KV drops from 1,700 to 850 MiB, which would go to the cache.
3. `--spec-draft-sampling probabilistic` and `-bs`.
4. `--load-mode none` (llama.cpp's own log suggests it for CPU overrides): it needs `--lazy-mode off`, so the 11 GB
   table would be read into RAM next to 19 GB of experts. Not tried.
5. The Q8_0 or BF16 table through `--ple` (a quality lever, 21.8 / 41 GB of disk).
