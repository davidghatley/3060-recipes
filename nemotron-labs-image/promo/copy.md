# Nemotron-Labs-Image launch copy

Tokens in `{{double braces}}` are filled from `../promo-data.json` (checked against `../runs/`) by `./render.sh` /
`tools/prep.py`, which writes `out/copy-filled.md`. A token with no value stays as it is.
The final, counted thread with handles and alt text is `out/post.md`.

---

## X thread

**1/**
A 1024×1024 image in {{wall}} s on a 12 GB RTX 3060: NVIDIA's Nemotron-Labs-Image (30B-A3B MoE), stock llama.cpp.

Stock flags → tuned:
per image {{stock_wall}} → {{wall}} s ({{x}})
decode {{stock_tps}} → {{tps}} tok/s
decoder: +{{decoder}} s on the GPU

Licence: non-commercial, research/evaluation only.

**2/**
The lever: the 25.4 GB file is twice the card, so every routed expert stays in RAM and llama.cpp's MoE cache keeps the ones image tokens use most on the GPU.

--cpu-moe --moe-cache-mib {{cache_mib}} --backend-sampling

MoE cache +{{cache_gain}}% over stock --fit. Sampling on the GPU +{{bs_gain}}% more.

**3/**
All 8 prompts at seed 42, no cherry-picking. No defects seen in the fox or the portrait.

The sign asked for FRESH BREAD DAILY and reads "FRESH BREAD AD / DAILY". The poster got a beige band nobody asked for; the apples are side-on, not top-down.

**4/**
Limits:
- the model card's line (-ngl 99 -c 6144 -np 1) does not load on 12 GB
- tuned and stock give different images at the same seed
- drift vs BF16: not measured
- text in images is hit and miss (the sign above)

**5/ thanks**
Thanks:
Method: @0xSero's inference-optimisation skill
Model and decoder: @nvidia Nemotron Labs
GGUF and converter patch: @atomic_chat_hq
Engine: llama.cpp by @ggerganov and @ggml_org (MoE cache, backend sampling)
12 GB comparison point: ComfyUI port by https://huggingface.co/PedroMarinhoDev

**6/ links**
Recipe, generate script, every image with its prompt and seed, and the raw ledger: https://github.com/davidghatley/3060-recipes/tree/main/nemotron-labs-image

Same card? Post your numbers.

---

## Unused fills, kept for the LinkedIn / README blurb

Tuning sample: stock --fit {{ctl}} → MoE cache {{cache}} tok/s; -bs {{bs_ctl}} → {{bs}}. {{tokens}} tokens per
1024×1024 image. The model card's line asks for {{card_mib}} MiB on the card.
