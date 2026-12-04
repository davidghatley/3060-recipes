# Qwen4-35B-A3B launch copy

Tokens in `{{double braces}}` are filled from `../promo-data.json` (checked against `../runs/`) by `./render.sh` /
`tools/prep.py`, which writes `out/copy-filled.md`. A token with no value stays as it is.
The final, counted thread with handles and alt text is `out/post.md`.

---

## X thread

**1/**
{{dec}} tok/s from a 35B MoE on a 12 GB RTX 3060: Qwen4-35B-A3B, Unsloth's UD-Q4_K_M GGUF ({{gb}} GB), stock llama.cpp with no patches, 131k window.

Stock --fit → this recipe:
decode {{stock_dec}} → {{dec}} tok/s ({{x_dec}})
at 32k {{stock_32k}} → {{dec_32k}} ({{x_32k}})
prefill 8k {{stock_pp}} → {{pp_8k}} ({{x_pp}})

**2/ how**
1. Unsloth's guide command does not load on 12 GB: its -ot switches --fit off. Experts go in RAM, {{cache_mib}} MiB cache on the card.
2. --moe-cache-cpu-share {{cpu_share}}: cache misses run on the CPU, not uploaded. {{share_ctl}} → {{s95}} ({{share_gain}})
3. Built-in MTP drafter, {{draft_n}} tokens: {{mtp_ctl}} → {{n2_dec}} ({{mtp_gain}})

**3/ limits**
Limits:
- 1M window does not fit: KV is 13.6 KB per token at q8_0, so 13.6 GB
- the drafter costs 25% of prefill; QW_PROFILE=nospec reads {{nospec_pp}} at 8k
- {{dec}} is the median of 3 runs ({{range}})
- the desktop held 1.9 GB of the card
- quant drift, vision, tool calls: not measured

**4/ run it, thanks, link**
Run it with the recipe's serve script; QW_PROFILE=nospec for long prompts.

Thanks:
Method: @0xSero's inference-optimisation skill
Model: @Alibaba_Qwen
GGUF and run guide: @UnslothAI
Engine: llama.cpp by @ggerganov and @ggml_org

https://github.com/davidghatley/3060-recipes/tree/main/qwen4-35b-a3b

---

## Unused fills, kept for the LinkedIn / README blurb

Runs {{runs}}. Table file {{table_gb}} GB, llama.cpp master {{commit}}. Decode at 120k {{dec_120k}}; prefill 32k / 124.5k {{pp_32k}} /
{{pp_124k}} (first token at 124.5k after {{ttft_124k_s}} s, {{ttft_124k_min}} min). Needles {{needles1}} at {{n1}} and
{{needles2}} at {{n2}}. codeeval {{code_on}} thinking on, {{code_off}} thinking off. `nospec` decode {{nospec_dec}},
prefill {{x_pp_nospec}} over stock. Expert cache with q8_0 KV {{cache_gain}} over {{cache_ctl}}. Share 0.50 {{s50}},
1.0 {{s100}}. Draft 1 token {{n1_dec}}, 3 tokens {{n3_dec}}; drafter prefill {{mtp_pp}}.
