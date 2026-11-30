# Raon-1-mini launch copy

Tokens in `{{double braces}}` are filled from `../promo-data.json` (checked against `../runs/`) by `./render.sh` /
`tools/prep.py`, which writes `out/copy-filled.md`. A token with no value stays as it is.
The final, counted thread with handles and alt text is `out/post.md`.

---

## X thread

**1/**
{{dec}} tok/s from a 30B MoE on a 12 GB RTX 3060: KRAFTON's Raon-1-mini (30B-A4B, Q4_K_M 19.7 GB) on their llama.cpp fork, full 262k window.

Stock --fit → this recipe:
decode {{stock_dec}} → {{dec}} tok/s ({{x_dec}}, best run)
at 128k {{stock_128k}} → {{dec_128k}} ({{x_128k}})
prefill 8k {{stock_pp}} → {{pp_8k}} ({{x_pp}})

**2/**
The experts live in RAM, a {{cache_mib}} MiB cache keeps the hot ones on the card, and KRAFTON's DFlash2 drafter guesses 3 tokens ahead.

--cpu-moe --moe-cache-mib {{cache_mib}} --spec-draft-n-max 3

The card's n 7 is {{n7_slower}} slower than no drafter: verify batches read the union of experts from RAM.

**3/**
The whole 262k window works: only 7 of 25 layers keep a KV cache, so 262k at q8_0 is 1.1 GB.

{{dec_128k}} tok/s at 128k, {{dec_245k}} at 245k. Prefill {{pp_8k}} / {{pp_32k}} at 8k / 32k.
Needles {{needles1}} exact at {{n1}} and {{n2}}.
codeeval {{code_off}} thinking off, {{code_low}} at effort low.

**4/ limits**
Limits:
- needs KRAFTON's llama.cpp fork
- the HF repo is gated (access on request, Apache-2.0)
- {{dec}} is the best run; repeats on a busier host read {{busy}}
- first token at 247k takes about {{ttft_247k_min}} min
- drift vs BF16, Korean quality and tool calls: not measured

**5/ thanks**
Thanks:
Method: @0xSero's inference-optimisation skill
Model, GGUF, DFlash2 drafter and llama.cpp fork: @Krafton_AI
DFlash, the block-draft method: z-lab https://huggingface.co/z-lab
Engine: llama.cpp by @ggerganov and @ggml_org

**6/ links**
Recipe, serve script, every run and the raw ledger: https://github.com/davidghatley/3060-recipes/tree/main/raon-1-mini

Same card? Post your numbers.

---

## Unused fills, kept for the LinkedIn / README blurb

Card line {{card_dec}}. Prefill 131k / 247k {{pp_131k}} / {{pp_247k}} (TTFT {{ttft_247k_s}} s at 247k). Expert cache alone
{{c5000}} ({{cache_gain}}, prefill {{cache_pp}}; 3000 MiB {{cache3000}}). q8_0 KV {{kv_gain}} over {{kv_ctl}}. n 3 {{n3_gain}}
over {{n3_ctl}}; at 128k {{deep_gain}}. n 7 {{n7_dec}} against {{n7_ctl}}. Needles at 247.4k: {{needles2}}.
