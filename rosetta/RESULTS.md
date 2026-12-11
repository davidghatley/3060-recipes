# Rosetta results

- GPU: RTX 3060 12 GB. **The desktop held 1.79 GB of it on the day.** CPU: i5-12500, 6 threads. RAM: 62 GiB.
- Model: rexion-ai/rosetta @ 098669ea, a rank-32 LoRA adapter (1,484,522,693 bytes, 434 tensors, Apache-2.0) for
  thinkingmachines/Inkling-2-Mini. It edits 193 weight tensors: six attention projections in each of the 24 layers, both
  expert tensors in each layer, and the output head.
- File served: `Rosetta-IQ4_NL.gguf`, 17,627,940,896 bytes, built here by `tools/build.sh` (sha256 611a6409…, `runs/Rosetta-IQ4_NL.sha256`).
  All 704 tensors have the name, shape, type and size they have in ggml-org's `Inkling-2-Mini-IQ4_NL.gguf` (`runs/check-types.txt`).
- Control: ggml-org's `Inkling-2-Mini-IQ4_NL.gguf` (17,627,940,768 bytes), no adapter, same settings (`VARIANT=base`).
- Runtime: the base recipe's build, stock llama.cpp master **f6d944f6d**, and its layout (experts of loop-core layers 6–17
  on the GPU, the rest in RAM, q8_0 KV, 6 threads). Window 48k, ubatch 512.
- Task test: Rosetta's verifier and prompts at HACKE-RC/rosetta @ 97eb35a5, benchmark rows from
  rexion-ai/rosetta-datasets @ e179131f (`eval_humaneval_track_b.jsonl`, 656 rows).
- Measured 2026-12-10. Raw: `runs/ledger.jsonl`, `runs/decompile/`, `runs/merge-report.jsonl`, `runs/final-check.jsonl`.

## Verdict

- **The adapter survives the 4-bit merge, measured with its own verifier.** 32 functions spread evenly over HumanEval-Decompile
  Track B (8 each at O0, O1, O2, O3), Rosetta's prompt with no signature, parameter registers and disassembly included,
  effort 0.35, temperature 0, one attempt, thinking closed at 10,240 tokens as in the paper's runs:

  | | Base Inkling IQ4_NL | Rosetta IQ4_NL |
  |---|---|---|
  | Passes the benchmark's tests | 24 of 32 (75.0%) | 26 of 32 (81.3%) |
  | Compiles with the tests | 27 of 32 | 32 of 32 |
  | Matches the binary under fuzzing | 23 of 32 (71.9%) | 23 of 32 (71.9%) |
  | Output tokens, all 32 | 158,739 | 70,282 (−55.7%) |
  | Output tokens per function, mean / median | 4,961 / 2,951 | 2,196 / 994 |
  | Ran into the thinking limit | 9 | 3 |
  | Seconds per function, the 23 run on an idle host | 179.2 | 87.3 |

  Rosetta wrote fewer tokens than the base on 30 of the 32 functions. On the tests, 21 functions pass with both files, 5 only
  with Rosetta, 3 only with the base and 3 with neither: the gap points the way the paper's does and 32 functions cannot
  resolve it. The paper's figures for the same benchmark at the same effort, all 656 functions, sampled at full precision
  through Tinker: base 76.83% and 5,423 tokens, Rosetta 85.37% and 2,048 tokens.
- **Per token it is the base model's speed.** Decode 30.3 tok/s between base controls at 30.3 and 30.2; prefill at 8k 375.8
  tok/s against 377.5 and 373.7. That is 61% of the ~50 tok/s ceiling for this layout ([THEORY.md](THEORY.md)).
- **A decompiled function takes 83 s on average** (32 functions, Rosetta, idle host; median prompt 2,308 tokens, prefill
  there 369 tok/s, decode 29.1 tok/s). The base model needs 179 s on the functions timed the same way.
- **The 64k default of the base recipe did not load today.** With 1.79 GB of the card taken by the desktop, the 1,330 MiB
  compute buffer for ubatch 1024 failed to allocate (`runs/fit0-base-64k-ub1024.txt`). The default here is 48k and
  ubatch 512; `ROS_PROFILE=roomy` is the base recipe's 64k.

## Speed (48k, ubatch 512)

Control on both sides, host idle (load average under 2 at each start), `tools/run.sh <label> speed`:

| Run | File | Decode, empty context (median of 6, range) | Prefill, 8k cold | Server VRAM | Server RAM peak |
|---|---|---|---|---|---|
| s01-base-a | base | 30.3 tok/s (30.2–30.5) | 377.5 tok/s (377.9, 377.1) | 10,014 MiB | 18,857 MiB |
| s02-rosetta | Rosetta | 30.3 tok/s (30.1–30.4) | 375.8 tok/s (374.6, 377.0) | 10,052 MiB | 18,538 MiB |
| s03-base-b | base | 30.2 tok/s (30.0–30.3) | 373.7 tok/s | 10,014 MiB | 18,893 MiB |

Time to first token on the 8k prompt: 21.3 s (Rosetta), 21.2 s (base).

## Deep context and needles (Rosetta, 48k, ubatch 512)

`tools/run.sh d01-rosetta deep`, weight file dropped from the page cache first so the RAM peak is the server's own:

| | |
|---|---|
| Decode after 32k of context (median of 6, range) | 26.6 tok/s (26.4–26.6) |
| Needles in a 23,657-token prompt | 3/3, prefill 352.6 tok/s |
| Needles in a 45,851-token prompt | 3/3, prefill 323.5 tok/s, decode after it 25.1 tok/s |
| Server VRAM after the 45.9k prompt | 10,014 MiB (card total 11,813 MiB, so 1,799 MiB was everything else) |
| Server RAM peak, page cache included / resident | 19,611 MiB / 19,170 MiB |

Host load average was 5.3 at the start of this run (another session's work); the speed table above was taken at under 2.

## What it needs, and what happens with less (fit check)

Requirement as measured on the default profile: **10.0 GB of VRAM for the server** (10,014 MiB after load and after the
45.9k prompt; 10,052 MiB after the speed test) on a card where everything else held 1.8 GB, **19.6 GB of system RAM when
RAM is plentiful**, 17.6 GB of disk, llama.cpp `f6d944f6d`.

Less system RAM, simulated: the server in a cgroup whose limit counts page cache, swap off, weight file evicted first
(`tools/evict.sh; GPU_RUN_MEM=<cap> tools/run.sh <label> speed`). The peak shows whether the cap bound:

| RAM allowed for the server | Decode | Prefill 8k | Peak reached |
|---|---|---|---|
| no cap that binds (44 GB) | 30.3 tok/s | 375.8 tok/s | 18,538 MiB |
| 20 GB | 30.4 tok/s | 377.7 tok/s | 18,777 MiB (cap not reached) |
| 16 GB | 30.2 tok/s | 375.9 tok/s | 16,384 MiB (at the cap) |
| 12 GB | 30.2 tok/s | 371.5 tok/s | 12,288 MiB (at the cap) |

Full speed down to 12 GB: only the experts that stay in RAM (about 8.5 GB) are read while serving; the rest of the file is
read once at load and its pages can be dropped. Below 12 GB was not tested. This is a simulation on one short test; a
machine that is really that small also has a slower first load.

A busier card, simulated by holding 600 MiB with `tools/fit_vram.sh` (card at 2,503 MiB before the server, against 1,790):

| Setting | Result with 2.5 GB of the card taken |
|---|---|
| default (48k, ubatch 512) | out of memory at load, on the 1,051 MiB compute buffer |
| `ROS_PROFILE=tight` (experts of layers 6–16 on the card) | out of memory at load, on a 1,107 MiB compute buffer |
| `tight` with ubatch 128 | loads, then out of memory on the first 8k prompt |
| experts of layers 6–15 on the card | out of memory at load: the compute buffer grows to 1,654 MiB |

Nothing tested serves with 2.5 GB of the card taken; moving more core layers to RAM makes the compute buffer larger, not
smaller. `ROS_PROFILE=tight` on today's card (1.8 GB taken): server VRAM 9,558 MiB (456 MiB less), decode 28.8 tok/s
(28.7–28.8), prefill 367.5 tok/s. Needles on `tight`: 3/3 at 45.8k; at 23.7k one run answered "I can't list those secret access codes"
(0/3, a refusal, not a retrieval miss) and the repeat found 3/3. Where between 1.8 and 2.5 GB the default stops loading was
not measured.

Two requests at once (`-np 2`, two 24k slots): loads, then CUDA out of memory when both slots start (`runs/np2-oom.txt`). Rejected.

## How the merge was checked

| Check | Result |
|---|---|
| Name map, checkpoint → GGUF: requantize each of the 193 checkpoint tensors to Q8_0 and compare with ggml-org's Q8_0 file | 193 of 193 byte-identical (153 directly, the 40 NVFP4 expert tensors after rounding to BF16 first) |
| Size of the adapter's edit, relative to the weight's norm | 0.14–0.25% on attention, head and gate/up experts; 0.03–0.05% on down experts |
| Rejected: add the edit to the GGUF's Q8_0 values and round again | what is left differs from the intended weights by 1.05–1.07× the edit's own norm |
| Rejected: Q8_0 as the intermediate for NVFP4-grid experts | edit over-applied 1.18× (gate/up) and 2.06× (down) on layer 7 |
| Shipped: F16 intermediate for experts of layers 0–19, Q8_0 from the checkpoint for the rest | edit kept 0.994–1.013 on attention, 1.000 on gate/up, 0.997–1.006 on down; layers 20–23 experts 1.012–1.014 and 1.144–1.175 |
| Tensor types and sizes of the finished file against ggml-org's IQ4_NL file | 704 of 704 equal |
| Quantization error of the finished file against the intended weights (five layers and the head) | 7.2–7.4% of the weight norm on IQ4_NL experts, 0.54–0.57% on Q8_0 tensors: the same as the base file against the checkpoint |
| Edit kept after the 4-bit step (projection of "Rosetta file − base file" on the edit) | 1.00 on Q8_0 attention and the head; 0.72–0.73 on IQ4_NL gate/up experts, 0.79–0.83 on IQ4_NL down experts |

"Edit kept" of 1.000 means the stored weights moved exactly as far along the adapter's direction as intended. The 4-bit
experts moved about three quarters of the way; the decompile test above was run on that file.

## What was tried

| # | Change | Result | Verdict |
|---|---|---|---|
| 1 | Prove the tensor name map on the base file | 193 of 193 byte-identical | accepted |
| 2 | Merge into the GGUF's Q8_0 values | most of the edit rounds away (1.05–1.07× its norm lost) | rejected |
| 3 | Q8_0 intermediate for the experts | edit over-applied 1.18× / 2.06× | rejected for layers 0–19 |
| 4 | F16 intermediate, then IQ4_NL with ggml-org's imatrix | same tensor types and sizes as the base file | shipped |
| 5 | Base recipe's 64k / ubatch 1024 | does not load beside a 1.79 GB desktop | default is 48k / ubatch 512 |
| S | Speed gate, base on both sides | 30.3 vs 30.3 / 30.2 tok/s | no cost per token |
| 7 | Decompile test, base vs Rosetta, 32 functions | 24 vs 26 pass, 4,961 vs 2,196 tokens per function | the adapter works at 4 bits |
| 8 | Deep context and needles at 48k | 26.6 tok/s after 32k; 3/3 at 23.7k and 45.9k | passes |
| 9 | Less RAM: 20, 16, 12 GB caps | 30.4 / 30.2 / 30.2 tok/s, prefill 378 / 376 / 372 | full speed down to 12 GB |
| 10 | Busier card (+600 MiB held): default, `tight`, `tight` ubatch 128, layers 6–15 | none serves | free the card instead |
| 11 | `ROS_PROFILE=tight` on today's card | 28.8 tok/s (−5%), 456 MiB less VRAM | kept as an option |
| 12 | Two slots (`-np 2`) for two functions at once | out of memory on the first pair of requests | rejected |

## Quality

- Decompile test: above. `tools/decompile.py selftest` on the same 32 functions, without a model: the benchmark's reference
  C passes 32 of 32 (tests and fuzzing), raw Ghidra output passes 19 of 32 tests and matches on 20 of 32 under fuzzing, so the
  verifier works here and the task is not trivial.
- Smoke: the merged file answers a chat prompt, an arithmetic prompt and a small coding prompt correctly with reasoning
  (`runs/smoke-ros-smoke.json`).
- `scripts/codeeval.py`, temperature 0, 8 short general coding tasks: 8 of 8 (`runs/codeeval-c01-rosetta.json`). The adapter
  did not break ordinary coding.

## Not measured yet

- The other 624 Track B functions and the paper's other benchmarks; effort 0.55 and 0.95; repair turns (the paper's CEGAR
  loop); ARM64 rows (no cross tools installed).
- KLD against a higher-precision Rosetta: the only such file is the 46.9 GB intermediate, which does not fit in RAM.
- Whether scaling the expert edit up before quantizing (to offset the 0.72–0.83 kept) changes the task result.
- The adapter applied at run time instead of merged (no runtime-adapter GGUF was built; see THEORY.md for why).
- Rosetta-Fast and Rosetta-Repair, the paper's other two adapters.
