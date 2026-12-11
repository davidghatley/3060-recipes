# 3060-recipes

Recipes for running models that are far too big for the GPU on this box: one RTX 3060 (12 GB), 62 GB RAM, i5-12500 and NVMe drives.
Each recipe lives in its own folder with a README, its scripts and a RESULTS.md that holds the measured numbers.

## Owner's rules
- Ask before sudo or touching other projects' envs.
- Never delete anything. Move it aside instead.
- GPU jobs always go through `~/anime-pipeline/tools/gpu_run` (see the gpu-share skill). Never kill processes you didn't start.
- Model weights live in `/mnt/models/llm/<name>/` and never go in this repo. `/` has almost no free space.

## Traps
- `gpu_run` caps RAM at 20 GB via `memcap` (cgroup MemoryMax), and that cap **counts page cache**.
  Engines that mmap experts (Strata, llama.cpp with `-ot exps=CPU`) need `GPU_RUN_MEM=44G`.
  The DeepSeek runs peaked at 31–35 GB, so 20 GB would bind. The effect of a low cap was not measured.
- `/mnt/models` is on the fast Micron NVMe. `/mnt/scratch` is a slower SK hynix BC501, so don't stream weights from it.
- Since 2026-11-19 `/mnt/models/llm/deepseek-v41-flash` is a symlink to `/mnt/archive` (a Seagate 7200 rpm HDD). DeepSeek on Strata decodes at ~0.46 tok/s from there, not ~5. Check `readlink -f` before benchmarking anything under `/mnt/models`.
- Since 2026-12-10 the files under `/mnt/models/llm/rosetta` are symlinks to `/mnt/big2t/models/llm/rosetta/` (the 2 TB 5400 rpm HDD, long-term storage). Copy `Rosetta-IQ4_NL.gguf` back to `/mnt/models` before serving or benchmarking it. The 46.9 GB build intermediate is in `build/` there.
- Run Python that reads downloaded files with `python -I`, from scripts kept outside the download dir.

## Site rules
- A recipe is not done until its `recipe.json` validates (`.venv/bin/python scripts/validate_recipe.py`). Every number in it cites a `RESULTS.md:line` that states it.
- A new person or project used by a recipe gets an entry in `site/data/credits.json` in the same change.
- Run `.venv/bin/python site/build.py --check` before pushing; it fails on broken links and on private paths (`/home/`, `/mnt/`, hostnames, e-mail).
- Pages styling comes from Secret Sauce (`~/Projects/secret-sauce`); lint pages with `sauce-lint --surface docs --theme both`.

## Layout
- `deepseek-v41-strata/`: DeepSeek-V4.1-Flash 763B MoE (ISTA GSQ-RCO IQ2_XXS) on the Strata engine
- `flint/`: Flint 40B-A2.5B MoE (Q4_K_M, 128k) on llama.cpp, experts in RAM with the MoE cache keeping hot ones in VRAM; `promo/` holds the Remotion video
- `qwen35-3d-coder/`: Qwen3.5-4B-3D-Coder (three.js scene writer) in VRAM, Q5_K_M on llama.cpp (restored MTP head is opt-in, 1.41x: no rollback bug and same pass rate, but 5/19 MTP pages fail on syntax errors vs 0/35 without, cause unknown: its tokens are ones plain decoding could pick)
- `inkling-2-mini/`: Inkling-2-Mini 26.4B looped MoE (IQ4_NL, 64k) on stock llama.cpp master f6d944f6d (no patches; the op-offload NaN is fixed upstream), loop-core experts on GPU, rest in RAM, ub 1024 (ub 512 with mmproj): 32.9 tok/s, 568 prefill at 8k (old build 29.0 / 144). The old 225a5345b + F16-mask build (`/mnt/scratch/llama.cpp/src-r2`, branch `r2-inkfix`) is `INK_BUILD=r2inkfix`; the other quants and the 128k profile still use it. Opt-in `INK_SPEC=dflash2` (incoai DFlash2 drafter, n 2, ub 128): code 33.0 → 40.8 tok/s; `INK_LOAD_MODE=none` +15% prefill
- `kintsugi-27b/`: Kintsugi-27B (Qwen3.8-27B dense, EXL3 trellis 2.47 bpw GGUF, 262k window) on the author's llama.cpp fork bundle v1.1.1; tiered K/V cache (VRAM cells + rest in RAM), DFlash2 drafter. `serve.sh` holds the GPU lock while serving (the bundle's launcher detaches)
- `qwen38-27b-family/`: four Qwen3.8-27B finetunes (pi-adapted, Huihui abliterated, DaisyRose, DavidAU Heretic) on llama.cpp master 225a5345b; one tuned config (q4_0 K/V, ub 256, FFN of layers 0–2 in RAM), `VARIANT=` and `Q38_PROFILE=fast|long` switches. MTP rejected
- `inkling-2-mini-uncensored/`: AtomicChat's baked AD-Q4_K (default) and nokeepai's Unbound LoRA (merged by `tools/merge_lora.py`) on the base Inkling build and layout at ub 96; refusal probe, KLD and LoRA-cost comparison
- `caveling-2-mini/`: caveman-so Caveling-2-Mini (Inkling-2-Mini finetune that reasons in fewer tokens; NVFP4-attnQ8, 48k) on the base Inkling build and layout via `../inkling-2-mini/serve.sh`; default 48k ub 512 (loads with 1.8 GB of desktop on the card): 28.4 tok/s, 355 prefill, 44% fewer output tokens than base at effort high. `CAV_PROFILE=roomy` 64k ub 1024 (unmeasured); drafter and mmproj did not fit. Port 8111
- `rosetta/`: rexion-ai Rosetta (decompilation LoRA for Inkling-2-Mini, Ghidra pseudo-C to C) merged into `Rosetta-IQ4_NL.gguf` by `tools/build.sh` (no published GGUF; weights rebuilt from the native checkpoint + delta, F16 experts then IQ4_NL; never merge into Q8_0 values, the delta is 0.2% of a weight and rounds away) on the base Inkling build and layout via `../inkling-2-mini/serve.sh`; default 48k ub 512: 30.3 tok/s (base 30.3), 376 prefill; 32 Track B functions at effort 0.35: 26 pass (base 24), 2,196 tokens per function (base 4,961). `ROS_PROFILE=roomy|tight`, `VARIANT=base`; `tools/decompile.py` runs Rosetta's verifier (env `/mnt/scratch/envs/rosetta-verifier`, repo `/mnt/scratch/src/rosetta-97eb35a`). Port 8113
- `sensenova-loop-9b/`: SenseNova-Loop-9B (official Q5_K_M with MTP head, satellitedown abliterated Q6_K) on llama.cpp `pr32588-0ba8e4adf`; 128k q8_0 KV with MTP n=2 (default variant only), `SNL_PROFILE=long` 256k q4_0 no MTP, mmproj on both. Nothing above 256k fits (flash-attention compute buffer)
- `maxwell-v1-flash/`: Maxwell-V1-Flash 35B-A3B MoE (AtomicChat AD-Q4_K-IQ4_XS, 64k) on llama.cpp `maxwell-4f969ad24` (d3c3e242c + AtomicChat port patch); all routed experts in RAM with a 1900 MiB MoE cache, `--load-mode none`, f16 KV, ub 1024, `GPU_RUN_MEM=44G`. Uncensored LoRA at runtime halves speed
- `nemotron-bolt-e4b/`: NVIDIA Nemotron-3.5-Bolt-E4B (Q4_K_M, 64k) all in VRAM on master 225a5345b with NVIDIA's DFlash drafter (n=7, `-bs`); `nospec` profile for long prompts, `multi` for 4 × 32k slots. Drafter carries an NVIDIA evaluation licence
- `qwen35-9b-heretic/`: DavidAU Qwen3.5-9B Defiant Fable Heretic (uncensored, MTP-Q6_K) all in VRAM on master 225a5345b; own MTP head n=2 with f16 K/V at 64k. `fast` profile uses a local copy with the BF16 output head requantized to Q8_0 (KLD 0.0001), `long` 192k q4_0
- `ternary-bonsai-27b/`: PrismML Ternary-Bonsai-2.5-27B (Qwen3.8-27B ternary, PTQ1_0-mtp 6.23 GB) all in VRAM on the PrismML fork `prism-b12232-f70247610` (Q2_0 runs on master); own MTP head n=3, 96k q8_0, 89.9 tok/s (stock 47.6). `TB_PROFILE=default|long|full|card|stock`, `VARIANT=base|q2|uncensored|uncensored-mtp|lora` (AtomicChat uncensored; local MTP graft in `/mnt/models/llm/ternary-bonsai-27b/local/`)
- `qwen38-27b-nariq/`: Qwen3.8-27B NariQ trellis 2.5/3.0 bpw all in VRAM on the nari-labs fork `nari-2644f7de4`; ngram-mod + Qwen3.5-0.8B Q4_K_M draft (`tools/make_draft.sh`), 64k, 41.9 tok/s; `NQ_PROFILE=long` 112k. Stock `run.sh` 1.7–2.8 tok/s (puts layers on the CPU). DFlash2 drafter refused by the fork
- `nemotron-labs-image/`: NVIDIA Nemotron-Labs-Image-30B-A3B text-to-image MoE (AtomicChat Q4_K_M) on master `b671865c7`; experts in RAM, 7000 MiB MoE cache, `-bs`; decoder in `/mnt/scratch/envs/nemotron-image` on the GPU. 61.5 s per 1024×1024 image (stock 108.6). NVIDIA OneWay Noncommercial License (research/evaluation only, covers the images). `--need` above ~10,900 MiB never gets the lock while ComfyUI idles
- `raon-1-mini/`: KRAFTON Raon-1-mini 30B-A4B MoE (Q4_K_M, 262k) on KRAFTON's fork `krafton-raon-b5547cce7`; experts in RAM, 4900 MiB MoE cache, q8_0 KV, DFlash2 drafter n 3 (the card's n 7 is −38%), `GPU_RUN_MEM=44G`, 62.7 tok/s (stock 44.0). `RA_PROFILE=nospec|prompt|stock|card`; thinking off per request with top-level `reasoning_effort: "none"`. A 247k prompt takes ~18 min to first token
- `qwen4-35b-a3b/`: Qwen4-35B-A3B MoE (Unsloth UD-Q4_K_M 23.7 GB + 11.5 GB n-gram table file, 131k) on stock master `59b716523`; experts in RAM, 3800 MiB MoE cache with `--moe-cache-cpu-share 0.95` (+24%), q8_0 KV, built-in MTP drafter n 2 with `--spec-draft-n-ubatch 64`, `GPU_RUN_MEM=44G`, 61.4 tok/s (stock 37.2). `QW_PROFILE=nospec|stock`; opt-in `QW_OMP_PASSIVE=1` (half the CPU time, 4–9% less decode). Unsloth's guide line fails on 12 GB (`-ot` turns `--fit` off); thinking off only via `enable_thinking: false` per request. 1M window does not fit
- `community/`: recipes from other 3060 owners, same layout
- `findings/`: one Markdown file per finding, frontmatter says whose it is (`provenance`) and cites evidence paths
- `schema/`: JSON schemas for `recipe.json`, credits, the site indexes and skills
- `skills/`: public agent skills (MIT), served by the site; never put `local-*` skills or machine paths here
- `site/`: the GitHub Pages generator (`build.py`, `components.py`), its assets and `data/` (credits, resources)
- `scripts/`: shared helpers (benchmark client, `validate_recipe.py`, `new_recipe.py` etc.)
- `notes/`, `docs/`: research notes
