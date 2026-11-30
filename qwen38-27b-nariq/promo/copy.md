# Qwen3.8-27B NariQ launch copy

Tokens in `{{double braces}}` are filled from `../promo-data.json` (checked against `../runs/`) by `./render.sh` /
`tools/prep.py`, which writes `out/copy-filled.md`. A token with no value stays as it is.
The final, counted thread with handles and alt text is `out/post.md`.

---

## X thread

**1/**
{{dec}} tok/s from Qwen3.8-27B on a 12 GB RTX 3060, every layer in VRAM: Nari Labs' NariQ 2.5 bpw file ({{gb}} GB) on their llama.cpp fork.

The fork's own run.sh → this recipe:
{{st25}} → {{dec}} tok/s ({{x25}})
thinking on {{think}}
{{dec_60k}} at 60k of a 64k window
~{{edit_both}} rewriting a file in context

**2/**
The lever: no MTP layer in these files, so two drafters the fork allows: ngram-mod (copies spans from context) and Qwen3.5-0.8B as a draft.

The 0.8B guesses 8 tokens; the 27B checks them in one pass. All layers on the GPU: 4 tokens cost 1.15× one.

ngram only {{long_dec}} → +draft {{dec}}

**3/**
NariQ is Nari Labs' quant format: trellis-coded PTQ (QTIP-style, exllamav3 tile layout) calibrated on coding-agent traces. Stock llama.cpp can't load it.

Prefill {{pp_8k}}/{{pp_32k}}/{{pp_60k}} at 8k/32k/60k. Needles 3/3 at 33k, 62k. Codeeval {{code}}.
Long: 112k window, 3/3 at 108k, {{long_105k}} tok/s at 106k.

**4/ limits**
Limits:
- the card's -c 131072 does not start on 12 GB (8 GB of f16 K/V)
- the fork's run.sh puts 16–26 layers on the CPU: {{st30}} / {{st25}} tok/s, runs stopped early
- 2.5 bpw is KLD {{kw}} / {{kc}} (wiki / code) from the 3.0 file; no BF16 reference
- {{ttft61}} s to first token at 62k

**5/ thanks**
Thanks:
Method: @0xSero's inference-optimisation skill
NariQ, the fork and libtrellis: Nari Labs https://huggingface.co/nari-labs
Trellis layout NariQ reads: exllamav3 by @turboderp_
Qwen3.8-27B and Qwen3.5-0.8B: @Alibaba_Qwen
0.8B GGUF, engine: llama.cpp by @ggerganov and @ggml_org

**6/ links**
Recipe, serve script, every run and the raw ledger: https://github.com/davidghatley/3060-recipes/tree/main/qwen38-27b-nariq

Weights: https://huggingface.co/nari-labs/Qwen3.8-27B-NariQ-GGUF
Fork: https://github.com/nari-labs/nari-llama.cpp

Same card? Post your numbers.

---

## Unused fills, kept for the LinkedIn / README blurb

3.0 bpw file ({{gb30}} GB): {{v30_dec}} tok/s at 40k, {{v30_37k}} at 37.7k, codeeval {{code30}}. Fork's run.sh on 3.0 bpw:
{{x30}}. Long profile empty {{long_dec}}, thinking on {{long_think}}. ngram-mod alone rewriting a file: {{edit_ngram}}.
Draft model over ngram-only: {{x_draft}}. Perplexity +{{pw}}% wiki / +{{pc}}% code against the 3.0 file. TTFT at 108k {{ttft108}} s.
