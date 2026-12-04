# qwen4-35b-a3b

Serving [Qwen/Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) on the RTX 3060 12 GB with stock llama.cpp.
It is a 35B MoE with 3B active per token (256 routed experts, 8 active, plus one shared expert) in 40 blocks: 30
Gated DeltaNet blocks (linear attention with a fixed-size state) and 10 Qwen Sparse Attention blocks. It also carries
a 20.5B-value n-gram embedding table, a one-block MTP head for speculative decoding and a vision encoder, and its
native window is 1,048,576 tokens. The weights are Unsloth's UD-Q4_K_M GGUF: 23.7 GB of model plus an 11.5 GB table file.

The 23.7 GB file does not fit in 12 GB, so experts live in RAM. This recipe is about four things:
- **the guide's command does not load here.** Its `-ot per_layer_token_embd=CPU` switches llama.cpp's `--fit` off,
  and every layer then goes to the card. Without it `--fit` works but picks a 4096-token window.
- **where the experts go.** Every routed expert stays in RAM and 3.8 GB of the card holds llama.cpp's MoE cache of
  the hot ones.
- **what happens on a cache miss.** By default llama.cpp uploads the missed expert to the card. Computing 95% of
  the misses on the CPU instead (`--moe-cache-cpu-share 0.95`) is +24% decode.
- **the built-in MTP drafter.** Two draft tokens are +27% decode. It needs its own context on the card and costs
  25% of prefill, so there is a profile without it.

Numbers and quality are in [RESULTS.md](RESULTS.md). The experiment log is [PLAN.md](PLAN.md), the ceilings are in
[THEORY.md](THEORY.md), and the raw data is in `runs/`.

## What you need

- A 12 GB card with about 9.9 GB free for the server (it loaded here with 1.9 GB of desktop on the same card).
- **System RAM: 26 GB free for the server gives full speed** on short prompts; the longest prompt used 29.4 GB. All the
  experts and the n-gram table live in RAM or page cache.
- 35.2 GB of disk on a fast drive, and llama.cpp at `59b716523` or later (Qwen4 support).

## Result

| Single user, 131k window | Stock llama.cpp `--fit` | **This recipe** |
|---|---:|---:|
| Decode, coding answer | 37.2 tok/s | **61.4 tok/s (1.65×)** |
| Decode at 32k context | 35.7 tok/s | **54.9 tok/s (1.54×)** |
| Decode at 120k context | not measured | **42.5 tok/s** |
| Prefill, 8k prompt | 376 tok/s (21 s to first token) | **459 tok/s (17.5 s, 1.22×)**; 617 with `QW_PROFILE=nospec` |
| Prefill, 32k / 124.5k prompt | 376 tok/s / not measured | **430 / 432 tok/s** (75 s / 4.8 min) |
| Needles at 64.4k / 124.5k (49% / 95% of the window) | not run | **3/3 / 3/3** |
| codeeval, thinking on / off | | **8/8** / 7/8 |
| Card / RAM | 11.05 GB / 24.8 GB | 11.8 GB / 29.4 GB |

- 61.4 tok/s is the median of three runs of the default (59.4, 61.4, 63.3).
- **The 1M window does not fit on this card.** KV is 13.6 KB per token at q8_0, so the full window needs 13.6 GB.
  This recipe serves 131,072 tokens.
- Speed holds at depth: prefill is 430–441 tok/s from 32k to 124.5k, because the sparse attention reads 2048
  selected tokens however long the prompt is.
- The card was shared with a desktop holding 1.9 GB. A card with less on it has room for a larger cache.
- Quant drift against a higher-precision file, vision and tool calls are not measured.

## Which config

| `QW_PROFILE=` | KV | MoE cache | ubatch | Drafter | Decode empty / at 32k | Prefill 8k / 32k | Use |
|---|---|---:|---:|---|---:|---:|---|
| **`default`** | q8_0 | 3800 MiB | 1024 | MTP, 2 tokens | 61.4 / 54.9 | 459 / 430 | everything |
| `nospec` | q8_0 | 4300 MiB | 1024 | none | 49.9 / not measured | 617 / 592 | long prompts with short answers |
| `stock` | f16 | none | 512 | none | 37.2 / 35.7 | 376 / 376 | the baseline (run with `QW_TABLE_OT=0 QW_CONTEXT=131072`) |

## Use it

```sh
scripts/hf_get.sh notes/qwen4-35b-a3b-weights.tsv   # from the repo root: both UD-Q4_K_M files and the mmproj, pinned and sha256-checked
./serve.sh                                          # OpenAI-compatible API on 127.0.0.1:8112
QW_PROFILE=nospec ./serve.sh                        # no drafter: faster prefill
QW_MMPROJ=1 ./serve.sh                              # with the vision projector (not measured)
QW_OMP_PASSIVE=1 ./serve.sh                         # OpenMP threads sleep: about half the CPU time, 4–9% less decode
```

The flags the default passes to `llama-server`:

```
-ngl 99 --cpu-moe --fit off -ot per_layer_token_embd=CPU --load-mode mmap --lazy-mode on
--moe-cache-mib 3800 --moe-cache-cpu-share 0.95 -ctk q8_0 -ctv q8_0 -ub 1024 -c 131072 -fa on
--spec-type draft-mtp --spec-draft-n-max 2 --spec-draft-n-ubatch 64
--jinja --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0
```

- Engine: ggml-org/llama.cpp master at 59b716523 or later (Qwen4 support is PR #33626). No patches.
- `--lazy-mode on` reads the n-gram table from the NVMe on demand, so the 11.5 GB file does not have to sit in RAM.
- `--spec-draft-n-ubatch 64` is required here: at the main ubatch of 1024 the MTP context asks for a 571 MiB compute buffer and the server fails to start.
- Thinking is on by default (the card's sampler settings for thinking mode are the defaults here). To switch it off
  for a request send `"chat_template_kwargs": {"enable_thinking": false}`. `"reasoning_effort": "off"` in the same
  field fails with a template error on this build; `low`, `high` and `xhigh` work.
- The server holds the shared GPU lock for its whole life and needs `GPU_RUN_MEM=44G` (set by `serve.sh`): the
  experts are read from page cache, which the memory cap counts.

## If it does not fit

Measured with a memory cap on this machine, not on smaller hardware ([RESULTS.md](RESULTS.md), "Less system RAM"):

| RAM left for the server | What happens |
|---|---|
| 26 GB (a 32 GB machine with little else open) | full speed: 63.1 tok/s decode, 433 prefill |
| 22 GB | 46.5 tok/s decode, 304 prefill |
| 18 GB | 19.2 tok/s decode, 224 prefill |
| 14 GB (a 16 GB machine) | 20.9 tok/s decode, 67 prefill |

It slows down instead of crashing because the weights are memory-mapped, so keep `--load-mode mmap --lazy-mode on` and
do not add `--mlock` or `--no-mmap`. If the server is killed or the machine freezes, close the browser first, then try
`./serve.sh --cache-ram 0` (the prompt cache can take up to 8 GB; not tested under a cap) or a smaller quant (not tested).
If the card runs out instead (`cudaMalloc failed: out of memory`), lower `QW_MOE_CACHE_MIB` by the amount in the error line.
`../skills/fit-check/scripts/classify_log.py <server log>` tells the two apart.

## Tools

- `tools/run.sh <label> <mode>`: one server start and one test mode (`speed`, `deep`, `pp`, `needles`, `code`, `codeoff`).
- `tools/batch.sh <script>`: several runs inside one GPU-lock hold; the batches that produced the numbers are in `tools/batches/`.
- `tools/srvtest.py`: prefill, decode and needle measurements from llama-server's own timings.
- `tools/gguf_info.py`: the header and per-tensor byte table in `runs/gguf-info-model.txt`.

## Credits

- Model: [Qwen team, Alibaba](https://huggingface.co/Qwen) (Apache-2.0).
- Weights: [Unsloth](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) Dynamic GGUFs, the split n-gram table files and the [run guide](https://unsloth.ai/docs/models/qwen4).
- Engine: [llama.cpp](https://github.com/ggml-org/llama.cpp) (Qwen4 support #33626, external table loading #31185, the MoE cache and `--moe-cache-cpu-share`).
- [Rui Carmo](https://github.com/rcarmo) ran the recipe on his own 3060 and found the OpenMP spinning cost; `QW_OMP_PASSIVE=1` is the result (58.3 tok/s against 61.2–64.4, server CPU time 120 s against 208–261 s over a test run).
- Method: [inference-optimisation-skill](https://github.com/sybil-solutions/inference-optimisation-skill).
