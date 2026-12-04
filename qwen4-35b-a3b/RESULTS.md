# Qwen4-35B-A3B results

- GPU: RTX 3060 12 GB (sm_86), 1.9 GB of it held by the desktop during these runs. CPU: i5-12500, 6 threads. RAM: 62 GiB.
  Bandwidth figures are the ones measured for the other recipes on this box: 342 GB/s VRAM, 57.1 GB/s RAM at 6 threads (`THEORY.md`).
- Model: Qwen/Qwen4-35B-A3B (35B MoE with 3B active; 40 blocks: 30 Gated DeltaNet + 10 Qwen Sparse Attention; 256
  routed experts top-8 plus a shared expert; a 20.5B-value n-gram embedding table read at block 1; a one-block MTP
  head; vocabulary 248,320; 1,048,576-token native window; Apache-2.0).
- Weights: unsloth/Qwen4-35B-A3B-GGUF @ 3ef64303, `UD-Q4_K_M` in two files: `…-00001-of-00002.gguf` (sha256 e726deb2…,
  23.66 GB: routed experts 19.2 GiB, dense weights 2.4 GiB, MTP block) and `…-00002-of-00002.gguf` (sha256 419b9385…,
  11.52 GB, the n-gram table as IQ4_NL). `runs/gguf-info-model.txt`.
- Runtime: stock ggml-org/llama.cpp master at **59b716523** (2026-12-03), no patches, CUDA build.
- Measured 2026-12-03. Speed rows: `tools/srvtest.py` (llama-server's own timings; decode = median of 6 capped coding
  answers with thinking off, prefill = median of 2 cold prompts), driven by `tools/gate.sh`, each tuning candidate
  between controls in one GPU-lock hold. Raw: `runs/ledger.jsonl`, `runs/batches/*.log`, `runs/server-*.log`.
  Host load is logged at the start and end of every run.

## Verdict

- **Ships: `serve.sh` default. Every routed expert in RAM, a 3800 MiB MoE cache of hot experts on the card with 95% of the cache misses computed on the CPU, q8_0 KV, the file's own MTP head as drafter with 2 draft tokens, ubatch 1024, the n-gram table read from the NVMe on demand, a 131k window. 61.4 tok/s decode at empty context (three runs 59.4–63.3), 54.9 at 32k and 42.5 at 120k; prefill 459 tok/s at 8k, 430 at 32k and 432 at 124.5k. Needles 3/3 exact at 64.4k and 124.5k, codeeval 8/8 with thinking on. Against stock `--fit`: 1.65× decode, 1.22× prefill.**
- **Unsloth's guide line does not load on 12 GB.** Its `-ot per_layer_token_embd=CPU` switches llama.cpp's `--fit` off, so every layer goes to the card and the 21.7 GB allocation fails. Without the `-ot` the table stays off the card anyway and `--fit` works, but it picks a 4096-token window. The baseline is that line without the `-ot` and with `-c 131072`: 37.2 tok/s, prefill 376.3.
- **Computing cache misses on the CPU is the biggest single gain.** With every miss uploaded to the card the cache config reads 40.4 / 38.5 tok/s; with `--moe-cache-cpu-share 0.95` it reads 49.9 (+24%), repeated at 49.1–50.0 in seven more runs. Uploads fall from 101–168 GB per run to 18 GB. At 0.50 it is 44.3, and at 1.0 it is 39.8: with no uploads the cache never follows the prompt.
- **The MTP drafter adds 27% decode and costs 25% of prefill.** 63.3 tok/s against 49.7 / 49.1 controls with 2 draft tokens (acceptance 0.73), prefill 463.0 against 618.4 / 619.8. One draft token reads 62.3 (acceptance 0.92), three read 56.3 (acceptance 0.56). The drafter needs its own context on the card, so the cache drops from 4300 to 3800 MiB to fit it.
- **f16 KV does not fit at 131k.** KV plus the indexer keys are 3,200 MiB at f16 and 1,700 MiB at q8_0. The f16 config loaded and then ran out of memory on its first 8k prompt.
- **Speed holds at depth.** Decode is 54.9 tok/s at 32k and 42.5 at 120k; prefill is 430–441 tok/s from 32k to 124.5k. The sparse attention reads 2048 selected tokens however long the prompt is.
- **The 1M window does not fit on this card.** KV is 13.6 KB per token at q8_0, so 1,048,576 tokens need 13.6 GB. This recipe serves 131,072.
- **Thinking off has one working switch.** `chat_template_kwargs: {"enable_thinking": false}` per request works. `--reasoning off` on the server with a request that sends `reasoning_effort`, and `reasoning_effort: "off"` in `chat_template_kwargs`, both fail with the template's "Conflicting thinking settings" error.

## Baseline vs tuned vs ceiling (single user, 131k window)

| Metric | Baseline: stock `--fit`, f16 KV, ub 512 | `nospec` profile | **Tuned (`serve.sh` default)** | Bandwidth ceiling |
|---|---:|---:|---:|---:|
| Decode, empty context | 37.2 (36.7–37.4) | 49.9 (seven repeats 49.1–50.0) | **61.4** (three runs 59.4 / 61.4 / 63.3), **1.65×** | 120 (no drafter) |
| Decode at 32k | 35.7 (35.7–35.9) | not measured | **54.9** (44.9–58.5), **1.54×** | |
| Decode at 120k | not measured | not measured | **42.5** (35.6–45.6) | |
| Prefill 8k (TTFT) | 376.3 (21.4 s) | 617.0 (13.0 s), 1.64× | **458.8** (17.5 s), **1.22×** | |
| Prefill 32k (TTFT) | 375.8 (85 s) | 591.7 (54 s) | **430.2** (75 s) | |
| Prefill 64.4k / 124.5k | not measured | not measured | **440.9** (146 s) / **431.7** (288 s) | |
| Needles 64.4k / 124.5k | not run | not run | **3/3 / 3/3** | |
| VRAM peak, card total (MiB) | 11,050 | 11,592 | 11,774 | 12,288 card, ~1,900 desktop |
| RSS peak (MiB) | 24,778 | 26,734 | 29,374 | 44G cap |
| Ready after launch, warm page cache | 4–8 s | 2–3 s | 2–3 s | |

- Baseline: `m02-stock-fit-131k` and controls `m02-ctl-a..c` (37.2 / 37.2 / 37.4), `d02-stock-32k`, `d02-stock-pp32k`.
- `nospec`: `m06-cpushare95` and `m06-ctl-a..g`; 32k prefill `q06-pp32k`.
- Tuned: `m11-mtp-n2` (63.3), `m11-ctl-b` (59.4), `m11-ctl-c` (61.4); the 8k prefill is the median of the same three runs (463.0 / 458.8 / 446.6). Depth, needles and code eval: `q11-*` in `runs/batches/b05-n3-deep.log` and `b06-qual.log`.
- The bandwidth ceiling counts bytes only, with everything on the card (21.7 GB, does not fit) and no drafter. The default is at 51% of it and the baseline at 31%. No practical ceiling was fitted: no layer sweep was run.
- First-token times at 64.4k and 124.5k are prompt tokens over prefill speed.

## What was tried

See PLAN.md for the full log with timestamps and controls.

| # | Change (from the row it names) | Decode / prefill 8k | Verdict |
|---|---|---:|---|
| 0 | Unsloth's guide line | does not load | `-ot` switches `--fit` off |
| 1 | guide line without the `-ot` | window 4096 | too small to compare |
| 2 | 1 + `-c 131072` | 37.2 / 376.3 | baseline |
| 3 | every expert in RAM + MoE cache 3400 MiB, f16 KV, ub 1024 | out of memory on the first 8k prompt | rejected |
| 4 | q8_0 KV, cache 4600 | 40.3 / 624.2 | accepted: +8% / +62% |
| 5 | cache 4300 (headroom) | 40.4 / 613.5 | base for 6–8 |
| 6 | `--moe-cache-cpu-share 0.95` | 49.9 / 617.0 | **accepted: +24%** |
| 7 | share 0.50 | 44.3 / 621.5 | rejected for 0.95 |
| 8 | share 1.0 | 39.8 / 618.9 | rejected (−20%) |
| 9, 10 | MTP drafter beside the 4300 MiB cache | CUDA out of memory at load | drafter ubatch 64, cache 3800 |
| 11 | MTP, 2 draft tokens, cache 3800 | 63.3 / 463.0 | **accepted: +27% decode, −25% prefill** |
| 12 | 1 draft token | 62.3 / 460.8 | noise against 2 |
| 13 | 3 draft tokens | 56.3 / 460.7 | rejected (−5%) |
| 14 | `OMP_WAIT_POLICY=passive` (lead: Rui Carmo) | 58.3 / 460.9 | not the default: about half the CPU time, 4–9% less decode |
| 15 | `GOMP_SPINCOUNT=0` | 58.9 / 460.2 | same trade |

## Quality

- Needles: 3 random codes at 10 / 50 / 90% of a document, temperature 0. **3/3 exact at 64,367 and 124,539 prompt tokens** (49% and 95% of the window).
- `scripts/codeeval.py` (8 small tasks, temperature 0) on the default: **8/8** with thinking on (`reasoning_effort: low`).
- The same eval with thinking off (`enable_thinking: false`): **7/8** (`matrix_spiral` fails with an IndexError).
- No loops in any decode sample (largest repeated-shingle share 0.03).
- Quant drift: **Not measured.** No higher-precision file is on disk (Q8_0 is 60 GB).

## Not measured yet

Vision (the mmproj file is downloaded and `QW_MMPROJ=1` passes it, but no image request was run), tool calls, concurrency (one slot only), windows other than 131k, ubatch other than 1024, `-bs`, probabilistic draft sampling, the Q8_0 and BF16 n-gram tables, cold-start time from an empty page cache, a quiet-host rerun of the bandwidth figures.

## Less system RAM (simulated, 2026-12-04)

The default profile inside a memory cap that counts page cache, with swap off and the weight files evicted from the page
cache before each run (`../skills/fit-check/scripts/ram_cap.sh`, `tools/batches/b09.sh`, `runs/batches/b09-ramcap-evict.log`).
The cap stands for the RAM a smaller machine has left for the server. Test: two 8k prompts and seven capped coding answers.

| RAM for the server | Decode, tok/s | Prefill 8k, tok/s | Peak inside the cap | Result |
|---|---:|---:|---:|---|
| 44 GB (control) | 62.3 | 434.6 | 26.6 GB | full speed; this is what the test uses when nothing limits it |
| 26 GB | 63.1 | 432.9 | 26.0 GB (at the cap) | full speed |
| 22 GB | 46.5 | 304.3 | 22.0 GB (at the cap) | runs, 25% less decode, 30% less prefill |
| 18 GB | 19.2 | 224.1 | 18.0 GB (at the cap) | runs, decode down to under a third |
| 14 GB | 20.9 | 67.4 | 14.0 GB (at the cap) | runs, prefill down to 15% |

- No run was killed and none failed a request: with the weights memory-mapped, too little RAM shows up as re-reading
  experts from the drive, not as a crash. The drive here is an NVMe reading about 1.3 GB/s; a slower drive loses more.
- The server process alone holds 9,884 MiB of the card (per-process figure, `m11` controls); the 11.7–11.8 GB card totals
  in this file include about 1.9 GB of desktop.
- Not tested: a real 32 GB or 16 GB machine, swap, long prompts under a cap (the uncapped 124.5k run peaked at 29.4 GB, so
  a 26 GB budget will slow down there), `--cache-ram 0` under a cap, smaller quants.
- An earlier batch (`b08`, labels `r26-`…`r14-default`) is void: the weights were already in page cache charged to another
  cgroup, the caps never bound (peak 3–9 GB) and every run read full speed.

