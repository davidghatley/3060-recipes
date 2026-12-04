# Caveling-2-Mini on a 12 GB card

Caveling-2-Mini is caveman-so's finetune of Inkling-2-Mini (26.4B looped MoE, 3.4B active, text + vision, Apache-2.0)
that reaches the same answers with less reasoning. Only the attention tensors differ from the base model, so it runs on
the [Inkling-2-Mini recipe](../inkling-2-mini/)'s engine and layout: loop-core experts on the GPU, the rest in RAM.

Measured (details and what is still open: [RESULTS.md](RESULTS.md)):

| 20 questions, same sampler and seed | Base Inkling | Caveling |
|---|---|---|
| Effort high: correct / output tokens | 20/20 / 14941 | 20/20 / 8349 |
| Effort low: correct / output tokens | 20/20 / 6780 | 20/20 / 5659 |

Per token it runs at the base model's speed (28.5 against 28.4 tok/s on the same config); the saving is in how many
tokens it writes.

| Default: 48k window, ubatch 512 | |
|---|---|
| Decode, empty context / after 32k | 28.4 / 25.1 tok/s |
| Prefill, 8k / 45.9k prompt | 355 / 310 tok/s |
| Needles at 23.7k / 45.9k | 3/3 / 3/3 |
| Card total (1.83 GB of it the desktop) / server RAM | 11.85 GB / 19.3 GB |

## What you need

- A 12 GB card with about 10 GB free for the server. The default was sized with 1.83 GB of the card taken by a desktop.
- About 19 GB of system RAM for the server, 17.6 GB of disk, llama.cpp at `f6d944f6d` or later.

## If it does not fit

| If | Use | Cost (measured) |
|---|---|---|
| the card runs out at load | `CAV_UBATCH=256` or `128` | prefill 221 or 128 tok/s instead of 355; about 80 or 120 MiB less |
| the card is nearly empty (desktop under 1 GB) | `CAV_PROFILE=roomy` (64k, ubatch 1024) | not measured for Caveling; the base model does 568 tok/s prefill there |
| you want the drafter or image input | they did not load beside a 48k window here (374 and 330 MiB short) | |

## Which file

Use `Caveling-2-Mini-NVFP4-attnQ8.gguf`. The card's recommended file keeps attention in BF16, which is 0.6 GB more on
the GPU; it did not load on the base layout here.

## Use it

```
./serve.sh                        # attnQ8, 48k window, ubatch 512, port 8111
CAV_PROFILE=roomy ./serve.sh      # 64k, ubatch 1024: needs a nearly empty card, not measured here
VARIANT=base ./serve.sh           # base Inkling with the same NVFP4 experts (control)
```

Set effort per request with `chat_template_kwargs: {"reasoning_effort": "high"}`.

## Tools

- `tools/effort_ab.py`: tokens and seconds to a finished answer on 20 checkable questions.
- `tools/run.sh`, `tools/gate.sh`, `tools/batch.sh`: one server start per test, inside one GPU-lock hold.

## Credits

- caveman-so: [Caveling-2-Mini](https://huggingface.co/caveman-so/caveling-2-mini) and its
  [GGUF files](https://huggingface.co/caveman-so/caveling-2-mini-GGUF)
- Thinking Machines: [Inkling-2-Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini)
- llama.cpp
