# raon-1-mini

Serving [KRAFTON/Raon-1-mini](https://huggingface.co/KRAFTON/Raon-1-mini) on the RTX 3060 12 GB with KRAFTON's
llama.cpp fork. It is a 30B MoE with ~4B active per token (128 routed experts, 6 active, plus one shared expert),
25 layers: 18 Raon Delta Attention layers (a linear-attention variant with a fixed-size state) and 7 gated-MLA
full-attention layers, four mHC residual streams, a 259,840-token vocabulary and a 262k window. The weights are
KRAFTON's own Q4_K_M GGUF (19.7 GB), and KRAFTON ships a DFlash2 draft model next to it.

- **The Hugging Face repos are gated:** access is granted on request (the licence is Apache-2.0).
- **It needs KRAFTON's fork** ([krafton-ai/llama.cpp, branch `raon-1-mini`](https://github.com/krafton-ai/llama.cpp/tree/raon-1-mini)).
  Upstream llama.cpp has the preview architecture but not the release file's reasoning-effort steering, the fused
  mHC/SiTU kernels or the DFlash2 target hooks.

The 19.7 GB file does not fit in 12 GB, so experts live in RAM. This recipe is about three things:
- **where the experts go.** Every routed expert stays in RAM, and 4.9 GB of the card holds llama.cpp's MoE cache of
  the hot ones. That beats `--fit`'s static split by 16% without the drafter (THEORY.md).
- **the drafter's length.** KRAFTON's card runs DFlash2 with 7 draft tokens. With experts in RAM that is 38% *slower*
  than no drafter: each verify batch reads the union of every token's experts from RAM. Three draft tokens are
  +14% at empty context and +42% at 128k, where the verify batch shares one pass over the attention cache.
- **the whole window works.** Only 7 layers keep a KV cache (576 values per token), so 262k at q8_0 is 1.1 GB.
  Needles come back exact at 131k and 247k.

Numbers and quality are in [RESULTS.md](RESULTS.md). The experiment log is [PLAN.md](PLAN.md), the ceilings are in
[THEORY.md](THEORY.md), and the raw data is in `runs/`.

## Result

| Single user, 262k window | Stock llama.cpp `--fit` (same fork) | **This recipe** |
|---|---:|---:|
| Decode, coding answer | 44.0 tok/s | **62.7 tok/s (1.43×)** |
| Decode at 128k context | 24.7 tok/s | **34.6 tok/s (1.40×)** |
| Decode at 245k context | not measured | **24.5 tok/s** |
| Prefill, 8k prompt | 497 tok/s (16 s to first token) | **820 tok/s (10 s, 1.65×)**; 1,186 with `RA_PROFILE=prompt` |
| Prefill, 32k / 131k / 247k prompt | not measured | **655 / 353 / 228 tok/s** (49 s / 6.2 min / 18 min) |
| Needles at 131k / 247k (50% / 94% of the window) | not run | **3/3 / 3/3** |
| codeeval, thinking off / on | | **8/8** / 7/8 (effort low) |
| Card / RAM | 10.96 GB / 21 GB | 11.7 GB / 20 GB (25–34 GB with page cache) |

- **A prompt near the top of the window takes about 18 minutes to the first token** (247k tokens at 228 tok/s).
  Prefill is attention-bound at depth: 820 tok/s at 8k, 353 at 131k. Plan long sessions around the prefix cache.
- The model card's own `llama-server` line loads on 12 GB (`--fit` picks the split) and runs at 41.6 tok/s, 2.4
  below stock flags: its presence penalty 1.5 and `--reasoning on` cost a little.
- 62.7 tok/s is 77% of the practical ceiling (81.8 tok/s, every expert in VRAM, which does not fit) and 55% of the
  bandwidth ceiling. Without the drafter the best is 55 tok/s.
- Repeated runs of the default on a busier host gave 58.5–61.2 tok/s (five controls in PLAN rows 13–16).

## Which config

| `RA_PROFILE=` | KV | MoE cache | ubatch | Drafter | Decode empty / at 128k | Prefill 8k | Use |
|---|---|---:|---:|---|---:|---:|---|
| **`default`** | q8_0 | 4900 MiB | 1024 | DFlash2 n 3 | 62.7 / 34.6 | 820 | everything |
| `nospec` | f16 | 5000 MiB | 1024 | none | 51.1 / 26.7 | 917 | prompt-heavy work with short answers |
| `prompt` | f16 | 4200 MiB | 2048 | none | 47.1 / not measured | 1,186 | long documents read once (RAG, agents reading files) |
| `stock` | default (f16) | none | 512 | none | 44.0 / 24.7 | 497 | the baseline |
| `card` | default | none | 512 | none | 41.6 / not measured | 493 | the GGUF card's line, verbatim |

`nospec` and `prompt` numbers come from the tuning runs (PLAN rows 3, 3/4 deep, 10), not from the qualification batches.

## Use it

```
# 1. weights (gated repo: request access first; pinned in ../notes/batch2/downloads.tsv)
#    KRAFTON/Raon-1-mini-gguf @ 5369b6d7 -> /mnt/models/llm/raon-1-mini/krafton/
#      raon-1-mini-Q4_K_M.gguf (sha256 38e9910c…), dflash-raon-1-mini-Q8_0.gguf (sha256 7ddb4223…)
# 2. engine: krafton-ai/llama.cpp branch raon-1-mini @ b5547cce7, CUDA build (tools/build.sh)
#    -> /mnt/scratch/llama.cpp/krafton-raon-b5547cce7/bin
# 3. serve (through gpu_run, OpenAI-compatible on 127.0.0.1:8110, model name raon-1-mini)
./serve.sh                          # default: experts in RAM + 4900 MiB cache, q8_0 KV, DFlash2 n 3, 262k
RA_PROFILE=nospec ./serve.sh        # no drafter, f16 KV, cache 5000
RA_PROFILE=prompt ./serve.sh        # ub 2048 for long prompts
RA_THINK=0 ./serve.sh               # thinking off unless a request asks for an effort
RA_PRESENCE=1.5 ./serve.sh          # the card's chat setting (default 0, the card's coding setting)
```

The launch line `serve.sh` runs:

```
llama-server -m raon-1-mini-Q4_K_M.gguf -ngl 99 --cpu-moe --fit off -c 262144 -np 1 -fa on --jinja \
  --moe-cache-mib 4900 --load-mode none -ctk q8_0 -ctv q8_0 -ub 1024 \
  --spec-draft-model dflash-raon-1-mini-Q8_0.gguf --spec-type draft-dflash --spec-draft-n-max 3 \
  --spec-draft-sampling probabilistic --spec-draft-ngl all --spec-draft-n-ubatch 128 \
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0 --presence-penalty 0
```

- It runs under `gpu_run` with `GPU_RUN_MEM=44G`: `--load-mode none` reads the experts into ~20 GB of process
  memory, and the memory cap counts page cache too. Every knob has an `RA_*` override (see the header of `serve.sh`).
- `--spec-draft-n-ubatch 128` is required: at the main ubatch of 1024 the drafter's LM-head logits buffer is
  1,081 MiB and the server fails to start.
- Thinking: send a top-level `"reasoning_effort"` of `none`, `low`, `medium`, `high`, `xhigh` or `max` per
  request. The fork turns it into the template's switch *and* the model's effort-steering vectors. `none` turns
  thinking off. The model's default effort is `high`.
- Sampling follows the card: temperature 1.0, top-p 0.95, top-k 20, presence 1.5 for chat and 0 for coding and
  math. Presence 1.5 lowers the drafter's acceptance a little (−8% decode, PLAN row 16).

## Tools

| Tool | What it does |
|---|---|
| `serve.sh` | the launcher: profile, placement, cache, KV, ubatch, drafter; holds the GPU lock while serving |
| `tools/build.sh` | builds the fork in its own worktree and build directory (same flags as the shared r2 build) |
| `tools/run.sh <label> <mode> [args]` | one server start/stop through `../scripts/with_server.sh` on port 8110, then `tools/gate.sh` |
| `tools/gate.sh` | one test mode: `speed`, `speedpp`, `deep`, `pp`, `needles`, `code`, `refusal`, `quality`, `load`; logs host load, RSS, cgroup peak and VRAM to `runs/ledger.jsonl` |
| `tools/srvtest.py` | speed, prefill and needle client (llama-server's own timings, drafter acceptance; from `../maxwell-v1-flash/`, switched to top-level `reasoning_effort`) |
| `tools/batch.sh` | one GPU-lock hold per batch file (`GPU_RUN_MEM=44G`) |
| `tools/lbench.sh` | `llama-bench` on the fork, inside a batch |
| `tools/gguf_info.py` | GGUF header and tensor summary (`runs/gguf-info-*.txt`) |

## Credits

- [KRAFTON AI](https://huggingface.co/KRAFTON) ([X](https://x.com/Krafton_AI), [krafton.ai](https://krafton.ai/en/)),
  for Raon-1-mini (Apache-2.0), its [Q4_K_M GGUF](https://huggingface.co/KRAFTON/Raon-1-mini-gguf), the
  [DFlash2 drafter](https://huggingface.co/KRAFTON/Raon-1-mini-dflash2) and the
  [llama.cpp fork](https://github.com/krafton-ai/llama.cpp/tree/raon-1-mini) with Raon-1 support and effort steering.
- [z-lab](https://github.com/z-lab/dflash), for DFlash, the block-draft method the drafter uses.
- [llama.cpp](https://github.com/ggml-org/llama.cpp) and ggml-org, for the engine the fork builds on, `--cpu-moe`,
  the MoE cache, `--load-mode`, speculative decoding and `llama-bench`.
- The sibling recipes [`../maxwell-v1-flash/`](../maxwell-v1-flash/) (tools and the MoE-cache layout) and
  [`../inkling-2-mini/`](../inkling-2-mini/) (layout and the needle client).
- The tuning method comes from 0xSero's [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill):
  ceilings first, one change at a time between controls, output gated as well as speed.
