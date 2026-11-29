# raon-1-mini: experiment log

KRAFTON Raon-1-mini (30B-A4B MoE, 128 experts top-6 + 1 shared, 25 layers: 18 Raon Delta Attention + 7 gated MLA,
mHC with 4 streams, 262k window, Apache-2.0) as KRAFTON's Q4_K_M GGUF (KRAFTON/Raon-1-mini-gguf @ 5369b6d7), with
KRAFTON's DFlash2 drafter (Q8_0, same repo). Engine: KRAFTON's llama.cpp fork, branch `raon-1-mini` @ b5547cce7
(build `krafton-raon-b5547cce7`). Test port 8110. Every row: config in `configs/`, raw data in `runs/` (server logs
`runs/server-<label>.log`, measurements `runs/ledger.jsonl`, batch logs `runs/batches/*.log`, llama-bench `runs/bench/`).
A/B rule: control / candidate / control in one GPU-lock hold, medians of 6 capped coding answers (thinking off:
`reasoning_effort: none`), one change per config. Ceilings: `THEORY.md`.

## Targets and constraints
- Single user. Decode tok/s at empty context and deep in the window; prefill at ~8k / ~32k / near the window; TTFT;
  startup; VRAM and RAM peak.
- Window: as much of 262k as fits. Only 7 layers have KV (8 KB/token at f16), so the full window costs ~2 GB of
  VRAM at f16 (THEORY).
- Memory: 12 GB card (desktop holds ~1 GB), gpu_run cap 44G (page cache counts; experts are read from RAM).
- Quality: needles 3/3 at ~50% and ~95% of the window, `scripts/codeeval.py`, output read for loops or garbage.
  No higher-precision Raon file is on disk (Q8_0 would be ~31 GB; /mnt/models has ~20 GB free), so quant drift is
  not measured unless a reference fits.
- GPU shared with the Nemotron-Labs-Image agent (port 8107) through `gpu_run`; batches under ~30 min.

## Engine check (2026-11-29)
- Upstream ggml-org master (b80ec40d0, 2026-11-29) has `raon1` since #32176 ("RAON-1-mini-preview", merged 2026-11-26).
  It does not know the release file's `ffn_effort_steer` tensors (5 layers) and has no Raon effort steering.
  PR #32200 (Raon-1-nano) is open. None of the existing local builds (newest master-b671865c7 / 225a5345b) has raon1.
- The GGUF card says to build KRAFTON's fork (`krafton-ai/llama.cpp`, branch `raon-1-mini`; "upstream support is
  pending"). It has 45 commits on upstream 412a363c6 (2026-10-19): the model, chat template, CUDA fusions (mHC,
  SiTU, recurrent gates, conv state), DFlash2 target features, probabilistic draft sampling, and per-request effort
  steering in the server. It also has `--cpu-moe`, `--moe-cache-mib`, `--load-mode` and `-bs`.
- Read before building: the diff touches model, ggml-cuda/metal kernels, conversion, server and tests. Added lines
  have no process spawning, network calls or env/home access (two HF URLs in converter comments and tables).
  `tools/ui/CMakeLists.txt` pins the prebuilt UI version to b11729. Built into its own worktree
  (`/mnt/scratch/llama.cpp/src-raon`) and build dir (`raon-build`) with `tools/build.sh`, so `src-r2` and the shared
  `r2-build` CMakeCache were not touched.

## Rejected elsewhere (not rerun without a new reason)
From `../maxwell-v1-flash/PLAN.md` (same engine family, also mHC + experts in RAM):
- Static layers next to a MoE cache of the same VRAM (−9%). `--moe-cache-cpu-share 0.90` (noise).
- Thread counts (6 won on this CPU in flint and inkling-2-mini).
- q8_0 KV was ~6× its byte cost at depth on Maxwell's GQA path. Raon's KV is MLA (one 576-dim latent head), a
  different kernel, so the KV type **is** rerun here.

## Log

| # | When | Change | Test | Control | Candidate | Verdict |
|---|---|---|---|---|---|---|
| — | 2026-11-29 09:33 | RAM bandwidth, `../flint/tools/membw.c` (`runs/membw.txt`) | membw | | 50.3 GB/s at 6 threads, 48.2 at 12, **with load average 10** (the other recipe's batch) | below the 57.1 measured on a quiet host for inkling-2-mini; ceilings keep 57.1 and the quiet rerun is logged below |
| — | 2026-11-29 09:36 | VRAM bandwidth, `../qwen35-3d-coder/tools/gpubw.py` (`runs/gpubw.txt`, `runs/batches/b00-baseline.log`) | gpubw | | SGEMV 340–342 GB/s on 1 GiB, 297 GB/s on an 8 MiB matrix | 342 GB/s confirmed |
| 0 | 2026-11-29 09:37 | The GGUF card's llama-server line, verbatim (`configs/00-card-line.json`, label `m00-card-line`): -c 262144, -np 1, --n-predict 32768, temp 1 / top-p 0.95 / top-k 20 / presence 1.5, `--reasoning on`, no placement flags (llama.cpp's `--fit` picks the split) | speed: 2 cold 8k prompts, 6 capped coding answers, `reasoning_effort: none` | | **loads on 12 GB** (fit chose the split: 10.91 GB on the card); decode **41.6** (41.2–41.7), prefill 8k **492.8** (TTFT 16.1–16.4 s); cgroup peak 20.7 GB, RSS 20.2 GB; ready 38 s after launch (first read of the file) | **card baseline**. Unlike Maxwell's card line, this one starts here |
| 1 | 2026-11-29 09:38 | Stock flags (`configs/01-stock-fit-262k.json`, `m01-stock-fit`): same `--fit` split, 262k, -np 1, `--jinja`, temp 1 / top-p / top-k from the card but presence 0, no `-fa on`, default ub/KV/mmap | speed | | decode **44.0** (43.0–44.0), prefill 8k **497.0**, 10.96 GB, cgroup peak 21.1 GB; ready 6 s (page cache warm) | **stock baseline**. 2.4 tok/s above the card line with the same split; the differences are presence penalty 1.5 and `--reasoning on`. Tested as its own lever later |
| 2 | 2026-11-29 09:39 | every routed expert in RAM + MoE cache 3000 MiB, f16 KV, ub 1024, load-mode none (`configs/02-cpumoe-cache3000.json`) | load | | **did not start**: `--moe-cache-cpu-share` is not in this fork (its base is 2026-10-19) | serve.sh no longer passes it; rerun in b01 |
| — | 2026-11-29 09:39 | llama-bench tg128, f16 KV, empty context, decode vs RAM-resident MoE layers (`runs/bench/lb01-ncmoe-sweep.log`) | bench | | ncmoe 25/22/19/17 (24/21/18/16 RAM layers) → **37.86 / 40.61 / 43.89 / 46.03** | linear fit **0.590 ms per RAM layer** + **12.23 ms fixed** (residuals ≤ 0.07 ms). Bandwidth predicts 0.585 ms read from RAM minus 0.10 ms saved on the GPU, so the RAM path runs at ~85% of 57 GB/s. All-GPU practical ceiling **81.8 tok/s**. Stock `--fit` (44.0) behaves like 17.8 RAM layers |
| 2b | 2026-11-29 10:55 | 02 rerun: every routed expert in RAM (`--cpu-moe`) + MoE cache 3000 MiB, f16 KV, ub 1024, load-mode none, `-fa on`, 262k (`configs/02-cpumoe-cache3000.json`, `runs/batches/b01-cache.log`) | speed | stock controls m01-ctl-a / -b: 43.9 / 43.8; pp 497.5 / 496.7 | decode **41.2** (38.4–43.8), prefill **870.7** (+75%); 9.78 GB | decode −6%: a 3000 MiB cache holds fewer hot experts than `--fit`'s static layers. Prefill gain is ub 1024 + load-mode none |
| 3 | 2026-11-29 10:57 | MoE cache 5000 MiB (`configs/03-cpumoe-cache5000.json`) | speed | 43.9 / 43.8; pp 497.5 / 496.7 | decode **51.1** (49.8–52.6), **+16%**; prefill **917.0**, **+85%**; **11.77 GB** on the card (~0.5 GB left) | **accept** (new best). 51.1 = 12.4 RAM-layer equivalents of 24 on the b00 line: ~48% of expert reads hit the cache, which holds 30% of the experts |
| — | 2026-11-29 11:13 | llama-bench tg64 at depth, ncmoe 19, ub 1024: f16 vs q8_0 KV (`runs/bench/lb02-kv-f16-depth.log`, `lb03-kv-q8-depth.log`, `runs/batches/b02-kv.log`) | bench | (same split at empty context: 43.89) | f16 **36.39 @ 32k, 24.05 @ 131k**; q8_0 **34.84 @ 32k, 21.64 @ 131k** | decode at depth is attention-bound, not byte-bound: f16 adds 18.8 ms/token at 131k where its KV bytes (1.06 GB) cost 3.1 ms. q8_0 adds another 1.2 ms at 32k and 4.6 ms at 131k. Much milder than Maxwell's 6× (MLA has one latent head) |
| 4 | 2026-11-29 11:29 | q8_0 KV + the freed VRAM as cache: 5000 → 5900 MiB (`configs/04-q8kv-cache5900.json`) | speed | 03: 51.4 / 50.8; pp 915.0 / 915.1 | decode **54.8** (52.2–57.0), **+7%**; prefill 937.7 (+2.5%); 11.74 GB | **accept at short context**: q8_0 saves 1.3 ms/token at empty context and costs ~1.2 ms at 32k (bench), so the break-even is near 32k. Measured at depth in b04 before choosing the default |
| 5, 6 | 2026-11-29 11:42 | DFlash2 drafter (card settings: draft-dflash, n-max 7, probabilistic; and n 3), MoE cache 4000 (`configs/05-…`, `06-…`, `runs/batches/b03-dflash.log`) | load | 03 controls: 51.5 / 51.4; pp 915.5 / 918.0 | **did not start**: the draft context's compute buffer (1,081 MiB at ub 1024: its LM-head logits are ub × 259,840 × 4 B) failed cudaMalloc after the cache was allocated (`runs/server-m05-dflash-n7.log`) | serve.sh now caps the drafter's ubatch with `--spec-draft-n-ubatch 128`; rerun in b05 |
| 5 | 2026-11-29 11:57 | DFlash2 n 7, drafter ub 128, cache 4000 (`runs/batches/b05-dflash.log`) | load | | **did not start**: a 135 MiB drafter compute buffer still failed cudaMalloc | needs a smaller cache: 05b |
| 6 | 2026-11-29 11:58 | DFlash2 **n 3**, drafter ub 128, cache 4000 (`configs/06-dflash-n3-cache4000.json`) | speed | 03 controls m03-ctl-e / -f: 50.7 / 51.5; pp 916.0 / 915.5 | decode **52.3** (43.9–58.5), acceptance 0.73 (606 of 837 drafted); prefill **803.7 (−12%)**; 11.81 GB | **noise** (+1.6% over the better control, inside the ±5% spread of its own samples) and −12% prefill. 3.3 tokens per verify step at ~63 ms per step, as THEORY predicted (62 ms): the 4-token verify batch reads ~3.7× the experts of one token |
| 5b | 2026-11-29 11:59 | DFlash2 **n 7** (card setting), cache 3000 (`configs/05b-dflash-n7-cache3000.json`) | speed | 50.7 / 51.5 | decode **31.8** (16.2–33.5, **−38%**), acceptance 0.44 (682 of 1,603); prefill 800.4 | **rejected**: 8-token verify batches read the union of up to ~40 experts per layer from RAM |
| 3/4 deep | 2026-11-29 12:01 | 03 (f16 KV, cache 5000) vs 04 (q8_0 KV, cache 5900): 6 capped answers after 127.9k tokens of code context (`runs/batches/b04-deep.log`, labels `d03-f16-128k`, `d04-q8-128k`) | deep | | f16 **26.7** (26.1–26.9), q8_0 **24.4** (23.8–24.6); context prefill 409.8 vs 414.1 tok/s (TTFT 312 s / 309 s) | **f16 is +9% at 128k, q8_0 +7% at empty context.** For a 262k-window model f16 + cache 5000 stays the default; q8_0 + cache 5900 becomes the short-context profile. Prefill at 128k is attention-bound (410 tok/s vs 917 at 8k) |
| 7 | 2026-11-29 12:33 | on 04 (q8_0 KV): DFlash2 **n 2**, drafter ub 128, cache 5900 → 4900 (`configs/07-q8-dflash-n2-cache4900.json`, `runs/batches/b06-spec-bs.log`) | speed | 04 controls m04-ctl-a / -b: 55.3 / 55.4; pp 936.6 / 940.2 | decode **59.4** (51.2–62.9, +7%), acceptance 0.67 (545 of 822); prefill 819.9 (−13%) | beats both controls; superseded by 8 |
| 8 | 2026-11-29 12:34 | same with DFlash2 **n 3** (`configs/08-q8-dflash-n3-cache4900.json`) | speed | 55.3 / 55.4 | decode **60.9** (54.8–65.7, **+10%**), acceptance 0.75 (620 of 819); prefill 820.1 (−13%); 11.79 GB | beats both controls by more than its spread's middle; **repeat before accepting** (b08), and check at depth. On the f16 config the same drafter was noise (row 6) |
| 9 | 2026-11-29 12:35 | backend sampling `-bs` on 04 (`configs/09-q8-bs.json`) | speed | 55.3 / 55.4; pp 936.6 / 940.2 | decode 55.2, prefill 877.4 (−6%) | **rejected** (noise on decode, costs prefill) |
| 10 | 2026-11-29 12:41 | `-ub 2048`, cache 5000 → 4200 (`configs/10-ub2048-cache4200.json`, `runs/batches/b07-ub.log`) | speedpp: cold 8k and 32k prompts + 6 answers | 03 controls m03-ctl-g / -h: decode 52.1 / 50.9; pp 8k 915.8 / 916.9; pp 32k 735.5 / 736.4 | prefill 8k **1185.5 (+29%)**, 32k **897.0 (+22%)**; decode 47.1 (**−8%**); 11.67 GB | a trade, kept as the `prompt` profile for long documents |
| 11 | 2026-11-29 12:44 | `-ub 512`, cache 5000 → 5400 (`configs/11-ub512-cache5400.json`) | speedpp | same | decode 53.4 (+2.5%), prefill 8k 629.0 (−31%), 32k 538.2 (−27%) | **rejected**: noise-level decode for a third of the prefill |
| 8 r2 | 2026-11-29 12:55 | 08 repeated between fresh 04 controls (`runs/batches/b08-spec-repeat.log`, `m08-r2`) | speed | m04-ctl-c / -d: 54.7 / 55.2; pp 941.7 / 939.4 | decode **62.7** (48.5–64.3, **+14%**), acceptance 0.72 (845 of 1,197); prefill 820.0 (−13%) | **win repeated: accept** |
| 8 deep | 2026-11-29 13:00 | 08 at 128k depth (`d08-q8-dflash-128k`) | deep | d04 (same KV, no drafter): 24.4 | decode **34.6** (25.4–37.4), **+42%**, acceptance 0.68 | the drafter pays more deep in the window: a 4-token verify batch shares one pass over the latent KV cache, and at 128k attention is most of the step |
| 12 | 2026-11-29 13:06 | f16 KV + DFlash2 n 3 + cache 4000 at 128k (`configs/12-f16-dflash-n3-cache4000.json`, `d12-f16-dflash-128k`) | deep | d03 (f16, no drafter): 26.7 | decode **33.2** (28.6–33.9), +24%, acceptance 0.70 | f16 no longer wins at depth once the drafter is on (33.2 vs 34.6 for q8_0), and it loses at empty context (row 6). **08 (q8_0 KV + DFlash2 n 3 + cache 4900) becomes the default candidate** |
| 13 | 2026-11-29 13:14 | DFlash2 n 4 (`configs/13-q8-dflash-n4.json`, `runs/batches/b09-spec-tune.log`) | speed | 08 controls m08-ctl-a / -b: 60.5 / 58.9; pp 822.2 / 820.8 | decode 59.2, acceptance 0.66 | **noise** (n 3 stays) |
| 14 | 2026-11-29 13:15 | `--spec-draft-sampling greedy` (`configs/14-q8-dflash-greedy.json`) | speed | 60.5 / 58.9 | decode **62.8** (52.3–67.2, +4%), acceptance **0.78** (0.69 on the controls) | beats both controls by > 3%; small against the ±8% spread of drafted samples: **repeat** (b10). Both draft samplings are lossless (the target samples and verifies) |
| 15 | 2026-11-29 13:16 | MoE cache 4900 → 5200 with the drafter (`configs/15-q8-dflash-cache5200.json`) | load | | **CUDA OOM** at load (drafter compute buffer) | rejected; 4900 is the largest cache next to the drafter at 262k q8_0 |
| 14 r2/r3 | 2026-11-29 13:24 | greedy draft sampling repeated twice between three fresh 08 controls (`runs/batches/b10-greedy-repeat.log`, `m14-r2`, `m14-r3`) | speed | m08-ctl-c / -d / -e: 61.2 / 58.5 / 59.8; pp 821.7 / 819.0 / 807.1 | decode **61.0** and **56.7**, acceptance 0.74 / 0.69 (controls 0.69 / 0.73 / 0.77) | **noise: rejected**. Across three runs greedy sits at 62.8 / 61.0 / 56.7 and the five probabilistic controls at 58.5–61.2; the row-14 gain did not repeat. Probabilistic (the card's setting) stays. Host load was 7–12 during b10, so all six runs saw the same noise |
| 16 | 2026-11-29 13:24 | presence penalty 1.5 (the card's chat setting) on 08 (`m16-presence15`) | speed | 58.5 / 59.8 | decode 54.3 (−8%), acceptance 0.66, max_loop 0.04 | a sampling setting, not a speed lever: it lowers draft acceptance a little. serve.sh keeps presence 0 (the card's coding setting); `RA_PRESENCE=1.5` for chat |

## Qualification (default profile = config 08: every routed expert in RAM, MoE cache 4900 MiB, q8_0 KV, DFlash2 n 3 probabilistic, ub 1024, load-mode none, 262k)

| Gate | When | Test | Result | Pass? |
|---|---|---|---|---|
| Q1 needles | 2026-11-29 13:53 | 3 codes at 10/50/90% of a 130.6k and a 247.4k document, temperature 0, effort low (`runs/batches/b11-qual-needles.log`, `q08-needles`) | **3/3 exact at 130.6k** (prefill 353.4 tok/s, TTFT 369 s) and **3/3 exact at 247.4k** (prefill 227.8 tok/s, TTFT 1,086 s); answer decode 23.0 / 17.7 tok/s; cgroup peak 25.0 GB, RSS 19.7 GB, card 11.74 GB | yes |
| Q2 codeeval, thinking off | 2026-11-29 13:55 | `../scripts/codeeval.py`, effort `none`, temperature 0 (`q08-code-nothink`, `runs/codeeval-q08-code-nothink.json`) | **8/8**, 138–1,095 tokens per answer, decode 41.7–60.3 tok/s | yes |
| Q3 decode at 245k | 2026-11-29 14:16 | 6 capped coding answers after 245.9k tokens of code context, thinking off (`runs/batches/b12-qual-deep.log`, `q08-deep245k`) | decode **24.5** (20.6–26.5), acceptance 0.68 (695 of 1,023), no loops; context prefill 228.5 tok/s (1,076 s, `runs/server-q08-deep245k.log`); cgroup peak 19.4 GB, card 11.76 GB | yes |
| Q4 prefill 32k | 2026-11-29 14:19 | 2 cold 32k prompts + 6 answers at empty context (`q08-pp32k`) | prefill **655.3** (TTFT 48.8–49.1 s); decode 58.5 (47.2–64.2), acceptance 0.74 | yes |
| Q5 thinking on | 2026-11-29 14:20 | speed gate with `reasoning_effort: low` (`q08-think`) | decode **59.4** (47.9–65.0), acceptance 0.66, max_loop 0.01; answers 152–640 tokens; prefill 8k 819.1 | yes |
| Q6 stock at 128k | 2026-11-29 14:31 | stock profile, 6 capped answers after 127.9k tokens of code context (`runs/batches/b13-qual-stock-code.log`, `d01-stock-128k`) | decode **24.7** (24.6–24.9); context prefill 296.7 tok/s (431 s, `runs/server-d01-stock-128k.log`); card 10.96 GB | baseline for the deep row: the default is 1.40× (34.6) |
| Q7 codeeval, thinking on | 2026-11-29 14:32 | `../scripts/codeeval.py`, `reasoning_effort: low` in the template kwargs, 8192-token cap (`q08-code-think`, `runs/codeeval-q08-code-think.json`) | **7/8** (`topo` fails an assert); 138–322 tokens per answer, shorter than with thinking off | yes (no loops, no garbage); higher efforts not run |

## STATUS (2026-11-29)

**Plateau reached; default = config 08.** The last four candidates on the default each failed to clear their controls:
DFlash2 n 4 (row 13, noise), greedy draft sampling (rows 14, 14 r2/r3: one +4% then two misses, noise), a 5200 MiB
cache (row 15, CUDA OOM), presence 1.5 (row 16, a sampling choice that costs 8%). By the plateau rule (three
consecutive candidates within noise or rejected) the hill-climb stops here.

What is left, and why it was not run:
- **Thread count**: 6 already won on this CPU for the same expert-in-RAM layout (flint, inkling-2-mini); the
  RAM-path line runs at ~85% of measured bandwidth, so little is left there.
- **`--no-op-offload`**: would move the prefill of RAM-resident experts to the CPU; prefill is the weaker number.
- **A shorter window with a bigger cache**: the whole 262k window costs 1.1 GB at q8_0 and passes the needles; the
  cache next to the drafter is limited by the drafter's buffers, not by the KV (row 15).
- **Kernel work**: the 12.23 ms fixed part per token (delta-attention layers, mHC, the 259,840-wide LM head) is
  2.2× its bytes; the q8_0 attention path at depth. Both are engine changes, outside a recipe.
- **Concurrency** (`-np` > 1): out of scope for this single-user recipe.

Open: quant drift (no reference fits on disk), thinking quality at efforts above `low`, Korean quality, tool calls.
