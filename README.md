<picture>
  <source media="(prefers-color-scheme: dark)" srcset="site/assets/readme-dark.png">
  <img alt="3060 recipes: measured ways to run models far larger than 12 GB on one RTX 3060" src="site/assets/readme-light.png">
</picture>

# 3060-recipes

How to run models that don't fit in VRAM on a single RTX 3060 12 GB (with 62 GB RAM and NVMe), with measured tokens/s.

**Site:** [davidghatley.github.io/3060-recipes](https://davidghatley.github.io/3060-recipes/) · for agents: [`llms.txt`](https://davidghatley.github.io/3060-recipes/llms.txt), [`recipes.json`](https://davidghatley.github.io/3060-recipes/recipes.json), [`AGENTS.md`](https://davidghatley.github.io/3060-recipes/AGENTS.md)

Own a 3060? [Report your numbers for a recipe or submit your own](CONTRIBUTING.md). The [`skills/`](skills/) folder has agent skills for finding, running and submitting recipes.

| Recipe | Model | Engine | Decode | Prefill |
|---|---|---|---|---|
| [deepseek-v41-strata](deepseek-v41-strata/) | DeepSeek-V4.1-Flash 763B, IQ2_XXS 2.00 bpw | Strata | 4.6–5.0 tok/s from NVMe (0.46 from a hard disk) | 90–125 tok/s |
| [flint](flint/) | Flint 40B-A2.5B MoE, Q4_K_M, 128k ctx | llama.cpp b12242 (experts in RAM + MoE cache) | 58.8 tok/s (stock 48.2); 47 @ 32k | 1,708 tok/s (stock 329) |
| [qwen35-3d-coder](qwen35-3d-coder/) | Qwen3.5-4B-3D-Coder, Q5_K_M | llama.cpp | 77.5 tok/s task-weighted (81 reasoning, 74 code); Q8_0 baseline 61. Restored MTP head gives 102 (opt-in: same page pass rate and tokens plain decoding would also pick, but more syntax-error pages, cause unknown) | 2,480 tok/s (32k prompt) |
| [inkling-2-mini](inkling-2-mini/) | Inkling-2-Mini 26.4B MoE (looped core ×3), IQ4_NL, 64k ctx | stock llama.cpp master f6d944f6d (loop-core experts on GPU, rest in RAM, ub 1024) | 32.9 tok/s (stock 17.5; old patched build 29.0); 29.0 @ 32k. Opt-in DFlash2 drafter: 40.8 code / 35.1 prose | 568 tok/s at 8k (stock 39; old build 144) |
| [kintsugi-27b](kintsugi-27b/) | Kintsugi-27B (Qwen3.8-27B dense), EXL3 trellis 2.47 bpw, 262k ctx | author's llama.cpp fork bundle v1.1.1 (tiered K/V cache, DFlash2 drafter) | 39.4 tok/s chat, 60.2 code with the drafter (16.2 / 16.1 without) | 600–660 tok/s |
| [qwen38-27b-family](qwen38-27b-family/) | Qwen3.8-27B finetunes: pi-adapted, Huihui abliterated, DaisyRose, Heretic; IQ2_M–IQ3_XXS | llama.cpp master (q4_0 K/V, FFN of layers 0–2 in RAM) | pi 16.6 tok/s at 32k (stock 7.9), 19.7 at 16k, 7.5 at 128k; Huihui 20.8, DaisyRose 14.4, Heretic 11.6 | 543 tok/s at 8k (stock 475) |
| [inkling-2-mini-uncensored](inkling-2-mini-uncensored/) | Inkling-2-Mini uncensored: AtomicChat AD-Q4_K (default), nokeepai Unbound merged | llama.cpp master + 2 patches (base layout, ub 96) | 29.6 tok/s (base 29.0); 24.1 @ 32k; answers 20/20 probe prompts (base 8), KLD 0.014 | 137 tok/s at 8k |
| [caveling-2-mini](caveling-2-mini/) | Caveling-2-Mini (concise-reasoning Inkling finetune), NVFP4 with attention in Q8_0, 48k | llama.cpp master f6d944f6d (base Inkling layout, ub 512) | 28.4 tok/s (base 28.4); 25.1 @ 32k; same 20/20 answers in 44% fewer output tokens at effort high | 355 tok/s at 8k |
| [rosetta](rosetta/) | Rosetta (decompilation adapter for Inkling-2-Mini), merged here into IQ4_NL, 48k | llama.cpp master f6d944f6d (base Inkling layout, ub 512); adapter merged from the native checkpoint | 30.3 tok/s (base 30.3); 26.6 @ 32k; 26 of 32 decompiled functions pass (base 24) in 56% fewer output tokens | 376 tok/s at 8k |
| [sensenova-loop-9b](sensenova-loop-9b/) | SenseNova-Loop-9B (looped), Q5_K_M + abliterated Q6_K, 128k (256k long profile) | llama.cpp master + PR #32588 (q8_0 KV, MTP n=2) | 31.7 tok/s thinking off, 33.5 on (stock 24.4); 15.8 @ 120k; long profile 10.2 @ 242k | 829 tok/s at 8k (stock 857) |
| [maxwell-v1-flash](maxwell-v1-flash/) | Maxwell-V1-Flash 35B-A3B MoE, AtomicChat AD-Q4_K-IQ4_XS, 64k ctx | llama.cpp d3c3e242c + AtomicChat port (experts in RAM + MoE cache, f16 KV, ub 1024) | 48.0 tok/s (stock 35.9); 33.6 @ 32k. Needles clean at 32k, not at ~62k | 787 tok/s at 8k (stock 364) |
| [nemotron-bolt-e4b](nemotron-bolt-e4b/) | NVIDIA Nemotron-3.5-Bolt-E4B, Q4_K_M, 64k ctx | llama.cpp master (all in VRAM, DFlash drafter n=7) | 190.4 tok/s thinking on (stock 75.9), 216.7 off; 157.8 @ 60k (stock 54.2) | 3,031 at 8k with drafter; 5,060 with `nospec` (stock 4,890) |
| [qwen35-9b-heretic](qwen35-9b-heretic/) | DavidAU Qwen3.5-9B Defiant Fable Heretic (uncensored), MTP-Q6_K, 64k ctx | llama.cpp master (all in VRAM, own MTP head n=2, f16 KV) | 64.3 tok/s (stock 39.4); 49.9 @ 60k; `fast` profile (Q8_0 output head) 78.3 | 1,681 tok/s at 8k (stock 1,787) |
| [ternary-bonsai-27b](ternary-bonsai-27b/) | PrismML Ternary-Bonsai-2.5-27B (Qwen3.8-27B ternary, 1.76 bpw) + AtomicChat uncensored, 96k ctx (262k full profile) | llama.cpp master (Q2_0) / PrismML fork (PTQ1_0), all in VRAM, own MTP head n=3 | 89.9 tok/s (stock 47.6); 55.7 @ 90k; uncensored MTP graft 93.5, probe 20/20 | 572 tok/s at 8k |
| [qwen38-27b-nariq](qwen38-27b-nariq/) | Qwen3.8-27B NariQ trellis 2.5 / 3.0 bpw, 64k ctx (112k long) | nari-labs llama.cpp fork, all in VRAM, ngram-mod + Qwen3.5-0.8B draft | 41.9 tok/s (fork's run.sh 2.8); 25.1 @ 60k; 3.0 bpw 21.9 plain | 360 tok/s at 8k |
| [nemotron-labs-image](nemotron-labs-image/) | NVIDIA Nemotron-Labs-Image-30B-A3B (text-to-image MoE, non-commercial licence), AtomicChat Q4_K_M | llama.cpp master (experts in RAM + 7000 MiB MoE cache, `-bs`) + NVIDIA decoder on GPU | 1024×1024 image in 61.5 s, 68.7 tok/s (stock 108.6 s, 38.7) | — |
| [raon-1-mini](raon-1-mini/) | KRAFTON Raon-1-mini 30B-A4B MoE, Q4_K_M, 262k ctx | KRAFTON llama.cpp fork (experts in RAM + MoE cache, q8_0 KV, DFlash2 drafter n=3) | 62.7 tok/s (stock 44.0); 34.6 @ 128k (stock 24.7); needles 3/3 at 247k | 820 tok/s at 8k (stock 497) |
| [qwen4-35b-a3b](qwen4-35b-a3b/) | Qwen4-35B-A3B MoE, Unsloth UD-Q4_K_M, 131k ctx | stock llama.cpp master (experts in RAM + MoE cache with CPU-side misses, q8_0 KV, built-in MTP drafter n=2, n-gram table on NVMe) | 61.4 tok/s (stock 37.2); 54.9 @ 32k (stock 35.7); needles 3/3 at 124.5k | 459 tok/s at 8k (stock 376); 617 without the drafter |

## Shared tooling

- `scripts/bench.py` streams prefill and decode timings and samples VRAM, RAM, CPU and disk reads. DeepSeek uses it.
- `scripts/codeeval.py` runs 8 Python tasks against asserts at temperature 0. Inkling's `tools/codeeval.py` delegates to it with the original port and output defaults.
- `scripts/lib_server.sh` owns readiness and cleanup for `scripts/with_server.sh` and the Flint, 3D Coder, DeepSeek and Inkling benchmark wrappers. It checks that a process in the launcher tree owns the listening socket before accepting HTTP readiness. On exit it stops the server or terminates the queued launcher tree.
- The 3D Coder's `qualify.sh` still identifies its server by port and needs the lock to be free. `evalrun.sh` acquires the GPU lock before starting its server.

## Site

`site/build.py` turns each recipe's `recipe.json`, README and RESULTS, the `findings/` notes and `site/data/` into the static site in `_site/` (HTML plus a Markdown twin of every page, JSON indexes, `llms.txt`). GitHub Actions builds and deploys it on every push to `main`.

```sh
python3 -m venv .venv && .venv/bin/pip install -r site/requirements.txt
.venv/bin/python scripts/validate_recipe.py --findings   # every recipe.json and finding
.venv/bin/python site/build.py --check                  # builds _site/, fails on broken links or private paths
```

## License

Scripts, patches, tools and skills: MIT ([LICENSE](LICENSE)). Recipe text, results and findings: CC BY 4.0 ([LICENSE-CONTENT](LICENSE-CONTENT)). Models and engines keep their own licenses.
