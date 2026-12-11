# Rosetta on a 12 GB card

Rosetta is rexion-ai's adapter for Inkling-2-Mini (26.4B looped MoE, Apache-2.0) that rewrites Ghidra decompiler output
into C that compiles and behaves like the binary. It is published as a 1.5 GB LoRA in the checkpoint's own tensor names,
with no GGUF, and its paper numbers were sampled from a hosted full-precision model. This recipe folds the adapter into the
4-bit file the [Inkling-2-Mini recipe](../inkling-2-mini/) serves, runs it on that recipe's engine and layout (loop-core
experts on the GPU, the rest in RAM), and checks with Rosetta's own verifier that the adapter still does its job at 4 bits.

Measured (details and what is still open: [RESULTS.md](RESULTS.md)):

| 32 functions, HumanEval-Decompile Track B, effort 0.35 | Base Inkling IQ4_NL | Rosetta IQ4_NL |
|---|---|---|
| Passes the benchmark's tests | 24 of 32 | 26 of 32 |
| Matches the binary under fuzzing | 23 of 32 | 23 of 32 |
| Output tokens per function, mean / median | 4,961 / 2,951 | 2,196 / 994 |
| Ran into the 10,240-token thinking limit | 9 times | 3 times |
| Seconds per function (the 23 timed on an idle host) | 179 | 87 |

Same prompt, same functions, temperature 0, one attempt each, no signature given. 32 functions is a small sample: it
shows the token saving clearly (fewer tokens on 30 of the 32); the pass-rate gap is in the direction the paper reports and
is not resolved at this size. The paper's full-benchmark figures, sampled at full precision: 85.37% and 2,048 tokens for
Rosetta, 76.83% and 5,423 for the base.

Per token the two files run at the same speed (30.3 against 30.3 and 30.2 tok/s); the saving is in how many tokens Rosetta
writes before it answers.

| Default: 48k window, ubatch 512 | |
|---|---|
| Decode, empty context / after 32k | 30.3 / 26.6 tok/s |
| Prefill, 8k / 45.9k prompt | 376 / 324 tok/s |
| Needles at 23.7k / 45.9k | 3/3 / 3/3 |
| On the card: server / everything else | 10.0 GB / 1.8 GB |
| Server RAM, page cache included | 19.6 GB |

## What you need

- A 12 GB card with about 10.1 GB free for the server. The default was sized with 1.8 GB of the card taken by a desktop.
- About 12 GB of system RAM for the server. With RAM to spare it uses 19.6 GB (the whole file stays cached); limited to
  12 GB it ran at the same speed, because only the experts that are not on the card are read while serving.
- 17.6 GB of disk for the file, llama.cpp at `f6d944f6d` or later.
- To build the file yourself: 52 GB of scratch disk, the base model's 19 GB checkpoint, ggml-org's Q8_0 and IQ4_NL files
  and imatrix, and about 40 minutes of CPU.

## If it does not fit

| If | Use | Cost (measured) |
|---|---|---|
| the machine has less RAM | nothing: it ran at full speed with the server limited to 16 GB and to 12 GB | none down to 12 GB (simulated with a memory cap); below that not tested |
| the card runs out at load and about 1.8 GB or less is taken by other programs | `ROS_PROFILE=tight` | 456 MiB less VRAM, decode 28.8 instead of 30.3 tok/s |
| more than about 2.5 GB of the card is taken | free the card: default, `tight`, `tight` with ubatch 128 and a 6–15 layout all failed there | |
| the card is nearly empty (under 1 GB taken) | `ROS_PROFILE=roomy` (64k, ubatch 1024) | not measured for Rosetta; the base model does 568 tok/s prefill there |
| you want two functions at once | `-np 2` ran out of VRAM on the first pair of requests | |

## Build the file

There is no download: `tools/build.sh` makes `Rosetta-IQ4_NL.gguf` (17.6 GB) from the adapter and the base model.

```
tools/build.sh          # merge (about 35 min) then quantize (about 5 min), CPU only
```

1. `tools/merge_adapter.py` rebuilds each of the 193 weight tensors the adapter touches from the checkpoint's own values
   plus the adapter's delta, and copies everything else from ggml-org's Q8_0 file.
2. `llama-quantize` then gives every tensor the type it has in ggml-org's `Inkling-2-Mini-IQ4_NL.gguf`, with their imatrix,
   so the result has the same sizes as the base file and the base recipe's layout fits unchanged.

Three things about this adapter that a generic LoRA merge gets wrong (measured, [PLAN.md](PLAN.md) #1 to #5):

- **It is not in PEFT layout.** Tensor names are the checkpoint's, expert adapters are 3-D with one side shared by all 128
  experts, and two expert projections are one fused tensor in the GGUF. The name map is proven, not assumed: all 193
  checkpoint tensors requantize to exactly the bytes in ggml-org's Q8_0 file.
- **Its edit is tiny**, 0.14–0.25% of a weight's norm (0.03–0.05% on the down projections). Adding it to a GGUF's 8-bit
  values and rounding again snaps most weights back: what is left is off by more than the edit's own size.
- **The 4-bit experts keep about three quarters of it.** Projected on the adapter's direction, the finished file moved
  0.72–0.83 of the intended distance on the IQ4_NL experts and 1.00 on attention. The test above is for this file as built.

## Use it

```
./serve.sh                        # Rosetta, 48k window, ubatch 512, port 8113
ROS_PROFILE=roomy ./serve.sh      # 64k, ubatch 1024: needs a nearly empty card
ROS_PROFILE=tight ./serve.sh      # one core layer fewer on the card: frees about 0.45 GB
VARIANT=base ./serve.sh           # base Inkling IQ4_NL on the same settings (the control)
```

Rosetta expects its own prompt (system prompt, Ghidra pseudo-C, optional register and disassembly hints) and a reasoning
effort: 0.35, 0.55 and 0.95 are the paper's low, medium and high. `tools/decompile.py` builds that prompt from Rosetta's
repo and scores the answers:

```
tools/decompile.py gen   --src <rosetta checkout> --dataset eval_humaneval_track_b.jsonl --n 32 --out gen.jsonl
tools/decompile.py score --src <rosetta checkout> --dataset eval_humaneval_track_b.jsonl --gen gen.jsonl --out scored.jsonl
```

For plain chat requests set effort with `chat_template_kwargs: {"reasoning_effort": 0.35}`.

## Tools

- `tools/build.sh`, `tools/merge_adapter.py`, `tools/check_types.py`: build the merged file and check it.
- `tools/decompile.py`: Rosetta's prompt and verifier against a local server (`gen` on the GPU, `score` on the CPU in a
  bubblewrap sandbox, `selftest` without a model).
- `tools/run.sh`, `tools/gate.sh`, `tools/batch.sh`: one server start per test; speed, deep context, needles, coding eval.
- `tools/evict.sh`, `tools/fit_vram.sh`: the lower-RAM and busier-card runs behind "If it does not fit".

Numbers and quality are in [RESULTS.md](RESULTS.md), the experiment log is [PLAN.md](PLAN.md), the ceilings are in
[THEORY.md](THEORY.md) (only what differs from the base's), and the raw data is in `runs/`.

## Credits

- rexion-ai (Rahul Chandelkar): [Rosetta](https://huggingface.co/rexion-ai/rosetta), its
  [code and verifier](https://github.com/HACKE-RC/rosetta) and [benchmark data](https://huggingface.co/datasets/rexion-ai/rosetta-datasets)
- Thinking Machines: [Inkling-2-Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini) and
  [tinker-cookbook](https://github.com/thinking-machines-lab/tinker-cookbook), whose merge code names the expert projections
- ggml-org: the base [GGUF files and imatrix](https://huggingface.co/ggml-org/Inkling-2-Mini-GGUF)
- llama.cpp
- Method: [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill)
