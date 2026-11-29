# qwen38-27b-nariq: plan and experiment log

Model: nari-labs/Qwen3.8-27B-NariQ-GGUF @ f886dfa7581169661d218f22fc83a186b78e385a:
`Qwen3.8-27B-NariQ-3.0bpw.gguf` (10.12 GB, sha256 1eaad934…, the card's default), `Qwen3.8-27B-NariQ-2.5bpw.gguf`
(8.44 GB, 2445372e…), `Qwen3.8-27B-NariQ-mmproj-BF16.gguf` (0.93 GB, 8832425f…). Manifest:
`../notes/batch2/downloads.tsv`. The 2.0 bpw file (6.75 GB, "weaker on math and agent tasks" per the card) was not
fetched.
Qwen3.8-27B hybrid (64 layers, 3 Gated DeltaNet : 1 full attention, 262k native window) with trellis-coded weights
(TRL2–TRL6 per tensor), a CPU-decoded TRL2 embedding and a 16-band LM head. No MTP layer.
Engine: nari-labs' llama.cpp fork (required: the TRL types are fork-only GGUF ids 44–49). Port 8109. GPU via gpu_run,
`GPU_RUN_MEM=24G`.
Method: [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill): ceiling first,
one change per config, a control on both sides, accept only if the candidate beats both, gate on long-context
retrieval and output quality. Ceilings: `THEORY.md`.

## Targets and constraints
- Everything in VRAM on the RTX 3060 12 GB (desktop holds ~1 GB). Single user (c1).
- Metrics: c1 decode at empty and deep context (thinking off and on), prefill 8k/32k/near-window, TTFT, startup,
  VRAM/RAM peak, largest stable window per bpw (needles 3/3 at ~50% and ~95%).
- Comparison on this card (numbers only from each recipe's RESULTS.md): `../qwen38-27b-family/`,
  `../kintsugi-27b/`, `../ternary-bonsai-27b/`.
- Quality: codeeval, NaN/garbage check, image input, KLD 2.5 vs 3.0 (no BF16 on disk). K/V quantization labelled
  lossy with KLD.
- Stock baseline: the card's command (`-ngl 99 -c 131072 --jinja` + samplers + mmproj) and the fork's `run.sh` start
  (`-m FILE --min-p 0 --mmproj … --fit-target 2560`, fit picks the rest).
- Every request caps `max_tokens`. One GPU job at a time; each lock hold under ~30 min; the Nemotron-Labs-Image
  recipe shares the queue and has priority.

## Earlier findings on this base model that bound the search (not rerun without a new reason)
- `../qwen38-27b-family/` (master 225a5345b, IQ3_XXS partly in RAM): q4_0 K/V and ub 256 were the levers (they kept
  weights on the GPU); `-t 12`, ub 128, mixed q8_0/q4_0 K/V did not help; MTP rejected (state copies + CPU verify).
  Here there is no RAM placement to trade, so ub/K/V only matter for the window: rechecked as window levers only.
- `../ternary-bonsai-27b/` (PrismML fork, all in VRAM): q8_0 K/V at the KLD floor, q4_0 ~10× the floor; `-bs`
  inside noise (not rerun). MTP was the big lever there; it does not apply (no MTP layer; the Bonsai MTP head is a
  different model).
- `../kintsugi-27b/`: trellis decode on this card reached ~49% of bandwidth (16 tok/s on 10.5 GB). Its DFlash2
  drafter shares the target's embedding and head; the nari fork refuses that by design (THEORY.md).

## Log

### 2026-11-29 05:00–05:50 setup
- Card read in full (data only, `/mnt/scratch/dl-untrusted/nariq-card/README.md` at the pinned revision). Claims:
  3.0 and 2.5 bpw "match BF16" on DeepSWE v1.1 (41.0 / 41.9 vs 39.8), Terminal-Bench 2.1 (63.8 / 60.2 vs 62.6),
  AIME 25+26 (98.3 / 96.5 vs 97.7), MGSM (93.1 / 91.8 vs 94.0), RealWorldQA (82.4 / 81.3 vs 82.4), with Claude Code as
  the harness at 262k context, thinking-mode sampling (temp 1.0, top-p 0.95, top-k 20, min-p 0). KL-vs-BF16 chart on
  coding-agent traces (values not tabulated). Decode on an RTX PRO 6000: 88.9 / 84.5 / 70.7 tok/s (3.0, 4k/16k/64k),
  99.2 / 93.8 / 77.5 (2.5), with `-fa on -ctk bf16 -ctv bf16 -t 1 -tb 16 --backend-sampling --samplers temperature`.
  Limits it states: fork required; Ampere/Ada/Hopper "slower than comparable GGUFs for now"; GeForce untested;
  K/V and activations stay BF16 "today"; no MTP module.
- Headers (`runs/gguf-*.txt`): no `blk.64` / nextn → no MTP head. `trellis.version = 1`, `trellis.lm_head_bands = 16`.
- Fork review: `nari/nariq/b12431` = 2644f7de4 (2026-11-25), 19 commits on ggml-org master a946eb541 (2026-11-16).
  Release `b12431-nariv0` = 9d5c990a2; the commits after it are docs/launchers/Windows plus a 2-line Metal change,
  no CUDA/CPU/model code. `git diff a946eb541 2644f7de4` (excluding `.github`): 94 files, +9.8k lines:
  ggml TRL1–6 types and ops (`ggml.c`, `ggml-trellis.cpp` reference, CPU `trellis.cpp`), CUDA `trellis.cu` + vendored
  libtrellis (decode/gemv/gemm/rotate, Apache-2.0), Metal kernels, model loader + `qwen35.cpp` (banded embedding/LM
  head, in-place DeltaNet state for 1-seq decode when trellis weights are present, fused q/k L2 norm), BF16 K/V
  support in the MMA flash-attention kernel (`fattn-mma-f16.cuh`), a check that refuses EAGLE3/DFlash drafters that
  would share a trellis-coded embedding/head, converter (`conversion/trellis.py`), tests, `nariq/` release tooling.
  Grepped every added C/C++/CUDA/CMake/Python line under ggml, src, common, tools, conversion, gguf-py, tests for
  process spawning, sockets, curl/http, getenv, home-directory access, encoded blobs, FetchContent/downloads: none
  (only two Apache licence URLs). CMake: the libtrellis static library for sm_80+ (arch 86 qualifies). The only
  network step in a build is upstream's UI asset fetch (`ggml-org/llama-ui` from HF, pinned b12431 in `nariq/ui.json`).
  `nariq/run.sh` (not used here) downloads the release binaries and model files with sha256 checks and starts
  `llama-server -m FILE --min-p 0 [--mmproj … --fit-target 2560]`; that start line is the `stock` profile.
- Build: added remote `nari` to `/mnt/scratch/llama.cpp/src-r2` (fetch only) and a separate worktree
  `/mnt/scratch/llama.cpp/src-nari` (detached at 2644f7de4), built by `tools/build.sh` in its OWN build dir
  `/mnt/scratch/llama.cpp/nari-build` (the shared `r2-build` and its CMakeCache are untouched). Output
  `/mnt/scratch/llama.cpp/nari-2644f7de4/bin`. Flags as `build-r2.sh` (arch 86, native, Ninja); FA K/V set = the
  fork's default (`q4_0-q4_0;q8_0-q8_0;f16-f16;bf16-bf16;f8_e4m3-f8_e4m3`).
- Build done 05:52 (`runs/build-nari.log`; cmake: "trellis: libtrellis … for 86"). 97 MB output, 289 MB build dir.

### 2026-11-29 05:53 b01: first light (`runs/batches/b01.log`)
- Card: RTX 3060, driver 615.78.08, 2100 MHz max SM, 170 W; 28 °C at start.
- llama-bench, `-ngl 99 -fa 1 -t 6`, f16 K/V:
  - 2.5 bpw: tg128 **23.84**, pp512 397.
  - 3.0 bpw: pp512 at ub 512 does not allocate (compute buffer 1,707 MiB on top of 9.4 GiB of weights); its tg
    came in b02.
- **Cost of a k-token forward (`-p k -n 0`, the verify-cost probe):** 2.5 bpw 22.9 / 41.1 / 60.5 / 80.1 / 98.4 /
  152.6 / 236.4 tok/s at k = 1/2/3/4/5/8/16, i.e. a 4-token forward costs **1.15×** a 1-token one, 8 tokens 1.20×,
  16 tokens 1.55×. 3.0 bpw the same shape (21.9 → 76.4 at k=4). The trellis gemv is not ALU-bound per row:
  batched verify is almost free, so speculation should pay if a draft source exists.
- Server smoke (2.5, 16k f16, greedy, 4 prompts): coherent answers, a well-formed `<tool_call>`, 23.4–23.6 tok/s;
  card total 10.2 GB; VmHWM 8.7 GB; cgroup peak 20.3 GB (both files in page cache); startup 1.5 s warm.

### 2026-11-29 05:55 b02: llama-bench levers (`runs/batches/b02.log`)
| Lever | Result | Verdict |
|---|---|---|
| 3.0 bpw tg128 | 22.58 ± 0.08 (2.5: 23.3–23.5) | 3.0 is only 3–4% slower for 21% more bytes: decode is not bandwidth bound (66% / 58% of the 33.9 / 40.6 ceilings) |
| 3.0 pp512 at ub 128 / 256 | 374 / 388 | ub 512 does not fit 3.0 at all with a context; ub 256 is the 3.0 setting |
| threads `-t 1 / 2 / 6` (2.5, tg128; the card uses `-t 1 -tb 16`) | 23.44 / 23.36 / 23.30 (first `-t 6` control 23.53) | inside noise: keep `-t 6` |
| K/V type at 16k depth (2.5, tg64 @ d16384) | f16 **21.81**, bf16 19.28, q8_0 20.22, q4_0 20.03 | f16 fastest; the card's bf16 is −12% on Ampere; quantized −7–8%, which buys window |
| ub for pp8192 (2.5) | ub 256 373, ub 512 382, ub 1024 does not allocate (3,430 MiB compute buffer) | the trellis prefill compute buffer grows ~3.3 MiB per ubatch token: ub is the window lever (256 costs 2%) |
- GPU at 71 °C / 1882 MHz at the end of b02.

### 2026-11-29 06:03 b03: speculation and sampling (2.5 bpw, 16k f16, thinking off; `runs/batches/b03.log`)
`tools/srvtest.py`: 6 × 256-token code answers (`code-0k`) and a new `edit` case (4 × 512 tokens: "rename
`TextWrapper` and return the whole file" on a ~1.1k-token slice of `textwrap.py`, which is what a coding agent's file
rewrite looks like). Medians:

| Config | code-0k | edit | Verdict |
|---|---:|---:|---|
| control a | 23.12 | 22.86 | |
| `--spec-type ngram-mod` (defaults: match 24, draft 48–64) | 22.96 (accept 0.21) | **140.46** (accept 0.83; first rep 82.5) | **accepted**: 6.1× on rewrites, inside noise on fresh code; edit output identical in length (2,108 chars) to the controls |
| 0.8B draft model (`-cd` arg) | – | – | did not start: `-cd` does not exist on this build (serve.sh fixed; rerun in b04) |
| `-bs` (backend sampling, the card's flag) | 23.12 | 22.92 | rejected: inside noise (as on `../ternary-bonsai-27b`) |
| control b | 22.96 | 22.81 | |
| Kintsugi DFlash2 drafter (`--spec-type draft-dflash`) | – | – | refused by the fork as the code says: "dflash needs the target model's token embedding and output, but the target has no plain one to share (missing, or trellis-coded)" |

### 2026-11-29 06:14 b04: a separate draft model (`runs/batches/b04.log`)
Qwen3.5-0.8B Q8_0 (ggml-org, 0.82 GB, own tied embedding/head, same `qwen35` tokenizer; already on disk for
`../qwen35-3d-coder/`) as `--spec-type draft-simple`, all on the GPU. 2.5 bpw, 16k f16, thinking off.

| Config | code-0k | edit | VRAM (card) | Verdict |
|---|---:|---:|---:|---|
| ngram-mod (control a) | 23.19 | 140.84 | 10.28 GB | |
| draft n4, p-min 0.75 | 36.63 (accept 0.91) | 55.33 | 11.25 GB | +58% on code |
| draft n8, p-min 0.75 | 43.50 (0.86) | 73.31 | 11.24 GB | +88% on code |
| draft n4, p-min 0 | 40.69 (0.81) | 55.73 | 11.25 GB | |
| ngram-mod + draft n4 ("both") | 42.55 (0.90) | 138.31 | 11.31 GB | keeps the ngram edit speed and adds the draft on fresh text |
| ngram-mod (control b) | 23.03 | 140.60 | 10.29 GB | |
- Every draft config beats both controls by far more than noise on code-0k; the edit case is best with ngram-mod in
  the chain. The draft costs ~0.97 GB of VRAM (model + its K/V + compute), i.e. window.
- `llama-fit-params` refuses to report when `-ngl` is set by the user; window sizes will be found by loading.

### 2026-11-29 06:22 b05: draft length and p-min, ngram-mod + 0.8B draft (`runs/batches/b05.log`)
2.5 bpw, 16k f16. Control = both n4 (b04's best mix).

| Config | code-0k (accept) | edit | think-on code-0k ×512 (accept) | Verdict |
|---|---:|---:|---:|---|
| both n4 p 0.75 (control a) | 37.83 (0.88) | 138.66 | 25.42 (0.75) | |
| both n8 p 0.75 | **44.12** (0.78) | 138.07 | – | above both controls (+17%): candidate, repeat in b07 |
| both n8 p 0 | 37.82 (0.59) | 137.82 | 21.48 (0.25) | rejected: p-min 0 wastes verify rows; thinking on drops below plain |
| both n12 p 0.75 | 40.34 (0.73) | 137.99 | – | rejected (below n8) |
| both n16 p 0 | 29.91 (0.37) | 138.03 | – | rejected |
| both n4 p 0.75 (control b) | 37.51 (0.88) | 138.19 | – | |
- Thinking on is where the draft helps least: reasoning prose is less predictable for the 0.8B model (n4: +10% over
  plain ~23). b07 measures thinking on for every candidate against an ngram-only control.

### 2026-11-29 06:33 b06: window load probes, round 1 (`runs/batches/b06.log`)
Start + one 32-token answer + VRAM. Only **2.5 bpw, ngram, f16 32k, ub 512** loaded (card 11.37 GB, 0.92 GB free).
Everything else failed, which puts the real windows well under THEORY.md's estimate:
- 2.5 + 0.8B draft at q8_0 48k / 64k: the draft's own K/V (6.4 KiB/token at q8_0: 306 MiB at 48k) or its 764 MiB of
  weights did not fit. With the draft the budget is weights 7.7 + 0.76 GB.
- 2.5 ngram q8_0 96k (K/V 3,264 MiB) and q4_0 196k (3,456 MiB): K/V buffer does not allocate.
- 2.5 both q4_0 128k: compute buffer (626 MiB at ub 256) does not allocate.
- **3.0 f16 16k ub 256 loaded but hit `CUDA error: out of memory` on the first request**; 3.0 q8_0 32k and q4_0 64k
  fail on the compute buffer (221 / 338 MiB at ub 256). 3.0 + draft does not load at 16k or 32k.
- So on this card (desktop ~1.0 GB) the 3.0 bpw file is a short-window file, as THEORY.md feared, and the draft model
  competes with the window. Round 2 (b08) brackets each case.

### 2026-11-29 06:54 b07: draft p-min and length with thinking on and off (`runs/batches/b07.log`)
2.5 bpw, 16k f16. Control = both n8 p 0.75 (b05's winner), run first and last. Medians of 6.

| Config | code-0k off (accept) | edit | code-0k think on (accept) | Verdict |
|---|---:|---:|---:|---|
| both n8 p 0.75 (control a) | 45.25 (0.80) | 138.15 | 26.52 (0.66) | |
| both n8 p 0.9 | 39.07 (0.90) | 138.13 | 24.85 (0.73) | rejected: below both controls on both |
| both n8 p 0.6 | 41.30 (0.80) | 138.29 | 28.41 (0.60) | not adopted: +9% thinking on but −7% off, spread 21–34 |
| both n6 | 35.16 (0.79) | 137.91 | 26.18 (0.71) | rejected |
| ngram-mod only | 23.00 (0.21) | 140.51 | 23.17 (0.18) | the no-draft baseline |
| both n8 p 0.75 (control b) | 44.00 (0.83) | 138.17 | 25.56 (0.64) | |
- n8 p 0.75 confirmed: +93% over ngram-only with thinking off, +12% with thinking on. Controls agree within 3% (off)
  and 4% (on). The edit case is set by ngram-mod (~138–140) whatever the draft does.
- Draft lever plateau: four rounds (b04, b05, b07) without a candidate beating the control by more than the noise on
  both thinking modes. Remaining questions for the draft are VRAM (b08) and the Q4_K_M draft's speed.

### 2026-11-29 06:56 b08: window load probes, round 2 (`runs/batches/b08.log`)
Start + one 32-token answer + card VRAM (`vram_now`, desktop ~1.0 GB included; the card has 12,288 MiB). One-sample
decode numbers here are not speed results (a 32-token answer; ngram hits of 186 tok/s are the probe repeating itself).

| Variant | Spec | K/V | Window | ub | Loads? | Card VRAM | Failing buffer |
|---|---|---|---:|---:|---|---:|---|
| 2.5 | ngram | q8_0 | 72k | 512 | no | | 460 MiB |
| 2.5 | ngram | q8_0 | 80k | 256 | no | | 410 MiB |
| 2.5 | ngram | q4_0 | 128k / 144k / 160k | 256 | no | | 626 / 698 / 150 MiB |
| 2.5 | both (Q8_0 draft) | q8_0 | 32k / 40k | 512 / 256 | yes | 11,583 / 11,861 MiB | |
| 2.5 | both (Q8_0 draft) | q4_0 | 64k / 80k | 256 | yes / no | 11,787 MiB | 270 MiB (draft context) |
| 3.0 | ngram | f16 | 8k | 256 | yes | 11,431 MiB | |
| 3.0 | ngram | q8_0 | 16k / 24k | 256 | yes | 11,471 / 11,743 MiB | |
| 3.0 | ngram | q4_0 | 32k / 48k | 256 | yes | 11,503 / 11,837 MiB | |
| 3.0 | ngram | q4_0 | 32k | 128 | yes | 11,511 MiB | |
| 2.5 + mmproj (GPU) | ngram | q8_0 48k, q4_0 96k | | 256 | no | | 248 / 888 MiB |
| 2.5 + mmproj (GPU) | both | q8_0 16k | | 256 | no | | first request OOM |
| 3.0 + mmproj (GPU) | ngram | q4_0 8k | | 256 | no | | 248 MiB |
| 2.5 | both (local Q4_K_M draft, draft K/V q4_0) | q8_0 | 40k / 48k | 256 | yes | 11,481 / 11,835 MiB | |
| 2.5 | both (Q4_K_M draft) | q4_0 | 96k | 256 | no | | 324 MiB (draft context) |
| 3.0 | both (Q4_K_M draft) | q4_0 | 16k | 256 | yes | 11,861 MiB | |
- The Q4_K_M draft saves ~380 MiB against the Q8_0 one at the same window (q8_0 40k: 11,481 vs 11,861 MiB).
- The 0.93 GB BF16 projector on the GPU does not fit next to either file with a useful window. b09 tries it on the
  CPU (`--no-mmproj-offload`, new `NQ_MMPROJ=cpu`) and brackets the windows with ~0.5 GB of headroom, since b06 showed
  a 3.0 load that passed and then hit OOM on its first request.

### 2026-11-29 07:00 b09: window load probes, round 3 (`runs/batches/b09.log`)
| Variant | Spec | K/V | Window | Card VRAM |
|---|---|---|---:|---:|
| 2.5 | ngram | q8_0 | 48k / 56k / **64k** | 11,001 / 11,309 / 11,617 MiB |
| 2.5 | ngram | q4_0 | 96k / **112k** | 11,323 / 11,683 MiB |
| 2.5 | ngram | q4_0 128k ub 128 | | first request OOM |
| 2.5 | both, Q8_0 draft | q8_0 32k / q4_0 48k | | 11,507 / 11,333 MiB |
| 2.5 | both, Q4_K_M draft (draft K/V q4_0) | q8_0 32k / q4_0 64k | | 11,151 / 11,521 MiB |
| 3.0 | ngram | f16 12k / q8_0 20k / q4_0 40k | | 11,689 / 11,605 / 11,657 MiB |
| 3.0 | both, Q4_K_M draft | q4_0 8k | | 11,681 MiB |
| 2.5 + mmproj on GPU | ngram | q8_0 16k / q4_0 32k | | 11,015 / 11,037 MiB |
| 2.5 + mmproj on CPU | ngram | q8_0 48k | | 11,001 MiB (same as without it) |
| 3.0 + mmproj on CPU | ngram | q4_0 32k | | 11,503 MiB |
- Working limit ~11.7 GB on the card: every load above that in b08 either failed or sat within ~0.4 GB of the edge.
  Candidate windows (to be qualified by near-window prefill, deep decode and needles): 2.5 q8_0 64k / q4_0 112k;
  3.0 q8_0 20k / q4_0 40k; with the draft 2.5 q8_0 40k (Q4_K_M draft) / q4_0 64k, 3.0 q4_0 8k.
- The projector on the CPU costs no VRAM, so image input does not need a smaller window; its speed is measured in
  the image test.
- Next: b10 KLD (which K/V type the defaults can use), b11 Q4_K_M vs Q8_0 draft speed A/B.

### 2026-11-29 07:07 b10: KL divergence (`runs/batches/b10.log`, `runs/kld/summary.txt`)
`tools/kld.sh`, 16 × 512 tokens of wikitext-2 test and of the shared code text, `-b 512 -ub 128` (the first attempt with
`-b 2048` asked for an 854 MiB compute buffer for four parallel sequences and failed: `runs/batches/b10-attempt1-b2048.log`).
Reference = the 3.0 bpw file with f16 K/V on the fork. **There is no BF16 copy on disk**, so this is not NariQ's error
against the original model: it is what 2.5 bpw and each K/V type change relative to the card's default file.

| Change | Mean KLD wiki | Mean KLD code | 99% KLD wiki / code | Same top token wiki / code | PPL ratio wiki / code |
|---|---:|---:|---:|---:|---:|
| Run-to-run floor (3.0 f16 again) | 0.000000 | 0.000000 | 0.00004 / 0.00003 | 100.0 / 100.0% | 1.0003 / 1.0000 |
| 3.0, K/V bf16 | 0.000002 | 0.000005 | 0.00004 / 0.00007 | 99.90 / 99.98% | 1.0003 / 1.0001 |
| 3.0, K/V q8_0 | 0.000008 | 0.000029 | 0.00008 / 0.00034 | 99.80 / 99.90% | 1.0003 / 1.0000 |
| 3.0, K/V q4_0 | 0.001922 | 0.004879 | 0.0174 / 0.0635 | 98.11 / 98.48% | 1.0021 / 1.0049 |
| **2.5 bpw, K/V f16** | **0.165308** | **0.315863** | 2.30 / 4.00 | 84.17 / 86.18% | **1.0757 / 1.1617** |
| 2.5 bpw, K/V q8_0 | 0.165321 | 0.315870 | 2.30 / 4.02 | 84.24 / 86.13% | 1.0757 / 1.1616 |
| 2.5 bpw, K/V q4_0 | 0.166932 | 0.315930 | 2.24 / 4.09 | 83.65 / 86.15% | 1.0771 / 1.1649 |
- **The two files are far apart:** 2.5 bpw disagrees with 3.0 on the top token 14–16% of the time and has 7.6% (wiki)
  and 16% (code) higher perplexity. For scale, the IQ3_XXS in `../qwen38-27b-family/` is quoted at KLD 0.124 against
  its own Q8_0 by its publisher (a finetune, not the base model). The card calls 2.5 bpw "BF16-level on agent tasks" from its own benchmarks; on plain text the
  3.0 file is clearly the better model, and which one is nearer BF16 cannot be measured here.
- q8_0 K/V is at the floor on both files; q4_0 costs ~0.002–0.005, 1/65–1/85 of the 2.5-vs-3.0 gap, so on 3.0 bpw
  q4_0 K/V buys the window (40k vs 20k) far more cheaply than switching files.
- Consequence for the profiles: 3.0 bpw with q4_0 K/V is the quality option, 2.5 bpw the speed / window option. The
  codeeval run on both decides how to word it.

### 2026-11-29 07:23 b11: Q4_K_M vs Q8_0 draft, and q4_0 main K/V with the draft (`runs/batches/b11.log`)
2.5 bpw, both n8 p 0.75, 32k, ub 256, main K/V q8_0 unless noted. Control = Q8_0 draft with its K/V at q8_0.

| Config | code-0k off (accept) | edit | think on (accept) | Card VRAM | Verdict |
|---|---:|---:|---:|---:|---|
| Q8_0 draft (control a) | 41.57 (0.82) | 137.95 | 24.64 (0.69) | 11,565 MiB | |
| Q4_K_M draft, draft K/V q4_0 | 42.85 (0.87) | 137.66 | 27.11 (0.68) | 11,203 MiB | **adopted**: same speed, −362 MiB |
| Q4_K_M draft, draft K/V q8_0 | 40.14 (0.84) | 137.55 | 28.53 (0.71) | 11,299 MiB | same speed, less saving |
| Q8_0 draft, main K/V q4_0 | 44.52 (0.83) | 137.87 | 25.13 (0.61) | 10,957 MiB | q4_0 main K/V does not slow decode at d0 |
| Q8_0 draft (control b) | 39.31 (0.86) | 136.63 | 23.81 (0.66) | 11,193 MiB | |
- The controls span 39.3–41.6 off and 23.8–24.6 on, so every row is inside noise on speed; the decision is on VRAM.
  A draft only changes which tokens get proposed: the target model verifies every one, so output quality is the
  target's own. The Q4_K_M draft is a local requant (`tools/make_draft.sh`, 8 s).
- With q4_0 K/V at the 3.0 KLD floor scale (b10) and no speed cost, every non-stock profile now uses q4_0:
  2.5 default = ngram-mod + Q4_K_M draft at 64k, 2.5 long = ngram-mod at 112k, 3.0 default = ngram-mod at 40k,
  3.0 fast = with the draft at 8k. b12/b13 qualify them.

### 2026-11-29 07:46 b12: 2.5 bpw default profile qualification (`runs/batches/b12.log`, 23 min hold)
ngram-mod + Q4_K_M 0.8B draft n8 p 0.75, q4_0 K/V, 65,536 window, ub 256. `tools/measure.sh … noeval`.
- Decode d0: 41.93 tok/s thinking off (accept 0.85), 25.65 thinking on (0.69); at 60k depth 25.05 (0.67).
- Prefill 8k / 32k / 60k: 359.5 / 329.8 / 298.6 tok/s (TTFT 22 s / 97 s / 202 s).
- Needles 3/3 at 32.8k and 3/3 at 61.8k. Card VRAM 11,557 MiB after the set; VmHWM 10.7 GB; ready in 2 s.
- **Passes the gates.** Coding quality (codeeval) for this profile runs in b18.

### 2026-11-29 08:09 b13: 3.0 bpw default and fast profile qualification (`runs/batches/b13.log`, 21 min hold)
| | 3.0 default (ngram-mod, q4_0, 40k) | 3.0 fast (ngram-mod + Q4_K_M draft, q4_0, 8k) |
|---|---:|---:|
| Decode d0 thinking off / on | 21.90 / 22.73 | 38.98 / 27.50 |
| Decode deep | 16.38 at 37.7k | 34.50 at 7.5k |
| Prefill 8k / 32k / near window | 371.7 / 341.3 / 334.8 at 37.7k | 359.3 at 8k |
| Needles | 3/3 at 20.4k, 3/3 at 38.2k | 3/3 at 4.0k, 3/3 at 7.1k |
| Card VRAM after the set | 11,699 MiB | 11,699 MiB |
| Ready | 15 s (first load of the 3.0 file into page cache) | 3 s |
- Both pass. 3.0 plain decode at d0 is 21.9 tok/s: 65% of its 33.9 tok/s bytes ceiling (THEORY.md), against 59% for
  2.5 bpw (23.8 / 40.6, b01). The smaller file is only 5% faster, not the 20% the byte counts predict: the trellis
  decode is partly compute-bound on Ampere, as the card warns.
- Plain decode falls 25% from d0 to 38k (21.9 to 16.4): each token also reads the 38k-token q4_0 K/V of the 16
  attention layers and the attention kernel is not at bandwidth there.
- cgroup peak 18.7 GB (page cache of both files counted): still under the 24 GB cap.

### 2026-11-29 08:35 b14: 2.5 bpw long profile, prefill and decode (`runs/batches/b14.log`, 26 min hold)
ngram-mod, q4_0 K/V, 114,688 window, ub 256.
- Prefill 8k / 32k / 105.7k: 370.9 / 341.3 / 272.7 tok/s; TTFT 388 s for the 105.7k prompt.
- Decode d0 22.96 tok/s (thinking off; ngram-mod finds little in a fresh code answer, accept 0.17), **11.61 at
  105.7k**: half the d0 speed, the attention over 105k cached tokens in 16 layers dominates there.
- Card VRAM 11,679 MiB after the set. Needles and thinking-on decode in b15.

### 2026-11-29 08:48 b15: 2.5 bpw long profile, needles and thinking on (`runs/batches/b15.log`, 12 min hold)
- **Needles 3/3 at 57.4k and 3/3 at 108.1k** (TTFT 183 s and 400 s; decode after them 14.9 and 11.4 tok/s).
- Thinking-on decode at d0: 23.79 tok/s (ngram-mod only).
- The long profile passes. With b12–b15 every non-stock profile has passed its window gates.

### 2026-11-29 08:50 b16: stock baselines (`runs/batches/b16.log`)
- **The card's command does not start on a 12 GB card** (either file): `-ngl 99 -c 131072` with the default f16
  K/V asks for an 8,192 MiB K/V buffer next to the weights ("cudaMalloc failed: out of memory"); `--fit` cannot
  rescue it because `-ngl` is set ("n_gpu_layers already set by user to 99, abort"). The card's speed table was
  measured on a 96 GB RTX PRO 6000.
- **The fork's `run.sh` start line** (`-m FILE --min-p 0 --mmproj … --fit-target 2560`) starts in 7–9 s with 4
  slots sharing a **4,096-token window** and the card at 9.4 GB (fit keeps 2.5 GB free for the projector's
  working memory, so the window is cut to fit's minimum). The 8k prefill test then fails with HTTP 400 (prompt
  longer than the window), which ended both stock runs early. b16b reruns them with a 3k prompt and records what fit
  chose (`llama-fit-params`).

### 2026-11-29 08:56 b17: codeeval and greedy prompts, 3.0 bpw default (`runs/batches/b17.log`, 6 min hold)
- `../scripts/codeeval.py` (8 tasks, temp 0, thinking on at effort medium, 8,000-token cap): **7/8**. `lru` fails
  with `NameError: name 'Node' is not defined` (a nested class referenced without `self.`); every answer stopped on
  its own (492–1,115 tokens). Output: `runs/codeeval-b17-30-default.json`.
- `tools/greedy.py` (8 fixed prompts, temp 0, 300-token cap): coherent answers in all 8, including a well-formed
  `<tool_call>` and correct-looking bash, TypeScript and maths; no repetition or garbage (`runs/greedy/`).

### 2026-11-29 09:00 b18: codeeval and greedy prompts, 2.5 bpw default (`runs/batches/b18.log`, 4 min hold)
- codeeval **8/8** (same settings as b17); every answer stopped on its own (361–1,161 tokens). With the draft the
  temperature-0 thinking answers decode at 33–48 tok/s, against 22–31 for 3.0 without one: the 8 tasks took 146 s
  of generation against 261 s.
- Greedy prompts: 8/8 coherent, `<tool_call>` well formed, the arithmetic right (403), no loops or garbage.
- 8 tasks cannot separate 7/8 from 8/8; with b10's KLD the honest summary is "both files code well; 3.0 is measurably
  closer to itself on plain text, and nothing here says which is closer to BF16".

### 2026-11-29 09:03 b19: image input through the BF16 projector (`runs/batches/b19.log`)
`tools/image_test.py` (a 448 × 448 PNG with a red circle, a blue square and a green bar; thinking off, temp 0).

| Setup | Found | Wall time for the image request | Decode after (code-0k) | Card VRAM |
|---|---:|---:|---:|---:|
| 2.5 default (draft, 64k) + projector on the CPU | 3/3 | 3.42 s (prompt 239 tokens at 86.7 tok/s incl. the encode) | 42.65 | 11,531 MiB |
| 3.0 default (40k) + projector on the CPU | 3/3 | 3.65 s | 21.98 | 11,687 MiB |
| 2.5, 32k, no draft + projector on the GPU | 3/3 | 1.69 s (213.3 tok/s) | 22.98 | 11,093 MiB |
- Image input works on both files. The CPU projector costs ~2 s per image and nothing in VRAM or decode speed, so
  `NQ_MMPROJ=cpu` is the recommended way; the GPU projector only pays for many images.

### 2026-11-29 09:15 b16b: stock baselines with a prompt that fits (`runs/batches/b16b.log`, `runs/fit-params-stock-*.txt`)
- `llama-fit-params` on run.sh's start line (`--fit-target 2560`): **3.0 bpw `-c 4096 -ngl 39`** (26 of 65 layers
  on the CPU), **2.5 bpw `-c 4096 -ngl 49`** (16 on the CPU). The server log agrees (4 slots, 4,096 window, card 9.4 GB).
- Decode, thinking off: **3.0 1.71 tok/s, 2.5 2.77 tok/s** (2 samples each; stopped there by hand, a full set would
  have held the lock ~45 min). Rough split: 3.0 puts ~26/64 of 9.79 GB (~4.0 GB) on the CPU and takes 585 ms
  per token; at the GPU's ~45 ms per 9.79 GB the GPU share is ~27 ms, leaving ~558 ms for ~4 GB, i.e. **~7 GB/s for
  the CPU trellis path** (2.5: ~2.0 GB in ~328 ms, ~6 GB/s). `../qwen38-27b-family/` measured ~31 GB/s for CPU
  IQ3_XXS, so a trellis layer in RAM costs ~4–5× what a k-quant layer does: offloading is not an option for NariQ.
- Prefill 3k: 291.2 (3.0) / 330.3 (2.5) tok/s.
- So on this card the tuned profiles are **12.8× (3.0) and 15× (2.5)** the fork's own launcher, and the card's
  command does not start (b16).

## Plateau and STATUS (2026-11-29 09:20)
Plateau rule: the last three rounds on speed (b07 draft p-min/length with thinking on, b11 draft quantization and
K/V type) produced no candidate above both controls by more than the noise; the remaining levers are either
measured as no-ops on this base model (threads, `-bs`, ub for decode) or impossible here (MTP: no layer; DFlash /
EAGLE3: refused by the fork; bf16 K/V: slow path on SM86). **Stopped.**

Qualification gates:
| Gate | 2.5 default | 2.5 long | 3.0 default | 3.0 fast |
|---|---|---|---|---|
| Starts on the 12 GB card with the desktop on it | yes (b12) | yes (b14) | yes (b13) | yes (b13) |
| Prefill near the window without OOM | 60.7k (b12) | 105.7k (b14) | 37.7k (b13) | 7.5k (b13) |
| Deep decode | 25.05 at 60k | 11.61 at 105.7k | 16.38 at 37.7k | 34.50 at 7.5k |
| Needles 3/3 at ~50% / ~95% | 32.8k / 61.8k | 57.4k / 108.1k | 20.4k / 38.2k | 4.0k / 7.1k |
| codeeval | 8/8 (b18) | same weights | 7/8 (b17) | same weights |
| Greedy prompts coherent, no NaN / garbage | yes (b18) | | yes (b17) | |
| Image input (projector on the CPU) | 3/3 (b19) | | 3/3 (b19) | |
| q4_0 K/V cost (KLD wiki / code; for 2.5 the rise over its f16 row) | +0.0016 / +0.0001 (b10) | same | 0.0019 / 0.0049 (b10) | same |

STATUS: done. Defaults: `VARIANT=2.5` default profile (speed and window); `VARIANT=3.0` for the file closer to
itself on plain text (b10). Open for David: which file to make the default given b10 (see RESULTS.md), whether a
BF16 or Q8_0 reference (~54 / ~29 GB) is worth fetching to settle it, and the draft-model choice for the site.
