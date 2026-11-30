# Ternary Bonsai 27B launch copy

Tokens in `{{double braces}}` are filled from `../promo-data.json` (checked against `../runs/`) by `./render.sh` /
`tools/prep.py`, which writes `out/copy-filled.md`. A token with no value stays as it is.
The final, counted thread with handles and alt text is `out/post.md`.

---

## X thread

**1/**
{{dec}} tok/s from a 27B dense model on a 12 GB RTX 3060, all in VRAM: Ternary Bonsai 2.5 27B (PTQ1_0, {{gb}} GB) on PrismML's llama.cpp fork, own MTP head n=3.

Stock llama-server → this recipe:
{{stock_dec}} → {{dec}} tok/s ({{x_dec}})
thinking on {{stock_think}} → {{think}}
96k window: {{dec_90k}} at 90k

**2/**
The lever: at 1.75 bits a weight the whole 27B fits on the card with room for its MTP head. The head drafts 3 tokens, the model checks them in one pass.

No MTP {{mtp_ctl}} → MTP n=3 {{mtp_n3}} (+{{mtp_gain}}%, 32k f16).

PrismML's own preset runs {{card_dec}} at 16k; this keeps that speed at 96k ({{window_x}}): q8_0 K/V, -ctkd/-ctvd q8_0.

**3/**
Window: prefill {{pp_8k}} / {{pp_32k}} / {{pp_90k}} tok/s at 8k / 32k / 90k. Needles 3/3 at 49k and 92k.
TB_PROFILE=long: 192k q4_0 + MTP, {{long_180k}} tok/s at 180k.
full: native 262k, no MTP, {{full_241k}} at 241k.

**4/**
Uncensored (32k f16): AtomicChat's baked file answers {{ref_baked}} (base {{ref_base}}) but has no MTP head: {{unc_baked}} tok/s.
Copy its 36 edited tensors into PrismML's MTP file: {{unc_graft}}. Runtime LoRA: {{unc_lora}}, KLD 3× the baked file.

**5/ limits**
Limits:
- PTQ1_0 needs PrismML's fork. The Q2_0 file runs on stock llama.cpp: {{q2_mtp}} tok/s with MTP
- 241 s to first token at 92k, 17 min at 248k
- error vs BF16 and concurrency: not measured

**6/ thanks**
Thanks:
Method: @0xSero's inference-optimisation skill
Model, fork, MTP head: @PrismML
Uncensored edit: @atomic_chat_hq
Base model: Qwen3.8-27B by @Alibaba_Qwen
Engine: llama.cpp by @ggerganov and @ggml_org

**7/ links**
Recipe, serve script, graft tool, every run and the raw ledger: https://github.com/davidghatley/3060-recipes/tree/main/ternary-bonsai-27b

The uncensored variants answer requests the original refuses. What they are used for is up to whoever runs them.

Same card? Post your numbers.

---

## Unused fills, kept for the LinkedIn / README blurb

Stock prefill at 8k {{stock_pp}}. Long profile empty {{long_dec}}. Q2_0 plain {{q2_plain}}. Graft and LoRA probes
{{ref_graft}} / {{ref_lora}}. KLD baked {{kld_baked}}, LoRA {{kld_lora}}. Codeeval {{code}} (graft {{code_graft}}).
Thinking-on speed-up {{x_think}}. VRAM {{vram}} GB.
