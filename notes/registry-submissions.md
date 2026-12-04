# Submitting the recipes to local-ai-registry

Flint went in as sybil-solutions/local-ai-registry#459 (merged 2026-11-23). The rest follow the same process.
Clone: `.external/local-ai-registry` (remotes `origin` = sybil-solutions, `fork` = davidghatley).

## What the registry requires (checked on origin/main 335a3c24, 2026-11-24)

- `lab.py try --on endpoint` writes the recipe; recipes are never written by hand. All six gates must pass
  (load, chat, reasoning, tools, context, speed).
- The image must be pinned by digest and built by a trusted builder (`lab/image_trust.py`). For us that means
  official `ghcr.io/ggml-org/llama.cpp:server-cuda12-bNNNN`. Patched or forked builds cannot go in.
- Weights: a Hugging Face repo at a full commit. Local requants or merged LoRAs cannot go in.
- KV floor: a card with more than 8 GB must hold at least 131,072 KV tokens (ctx x seqs).
- `needs.host_ram_gb` is the measured MemAvailable fall; `disk_gb` is the weight size.
- One change per PR. New models also need entries in `registry/models.json`. Then `make`, `make check`.

Official images that match our builds: `b12627` = master 225a5345b (exists), `b12242` (the Flint image).

## Per recipe

| Recipe | Image | Launch to submit | Status |
|---|---|---|---|
| nemotron-bolt-e4b | b12627 | 2x64k or 4x32k (`multi`); with the DFlash drafter if the lab accepts it, else no spec | Ready. Model entry exists. Check the drafter's NVIDIA evaluation licence is acceptable |
| qwen35-9b-heretic | b12627 | `long` 192k q4_0, HF `MTP-Q6_K` file (not the local Q8_0-head requant) | Ready. Needs a model entry |
| qwen38-27b-family | b12627 | `long` 128k, one PR per variant (pi, Huihui abliterated, DaisyRose, DavidAU Heretic) | Ready. `qwen3.8-27b-pi` exists; three model entries needed. Registry already holds an uncensored 3.8-27B, so these are in scope |
| qwen35-3d-coder | b12242 | Q5_K_M at 128k (only 64k was measured) | Needs a 128k run first. Needs a model entry |
| inkling-2-mini | b12627 | `INK_PROFILE=128k` (core 6-15, ub 64, q8_0 KV, no op offload) | Test first: the 128k row was on the shipped build; the patches are said to matter only at 64k, unconfirmed on the stock image |
| inkling-2-mini-uncensored | b12627 | AtomicChat baked AD-Q4_K only (the Unbound merge is a local file) at 128k | Same test as inkling-2-mini |
| sensenova-loop-9b | none | | Blocked until llama.cpp #32588 merges and ships in a release image |
| maxwell-v1-flash | none | | Blocked: needs the AtomicChat port patch, not upstream |
| kintsugi-27b | none | | Blocked: the author's fork bundle; needs an image from the author or sybil-solutions |
| deepseek-v41-strata | none | | Blocked: Strata engine; the weights are now on the HDD as well |

## Steps per recipe (as for Flint)

1. `git fetch origin && git switch -c <model>-rtx-3060-12gb origin/main`.
2. No GPU: write `registry/launches/<id>.json` from `serve.sh` (args, image digest, HF repo@commit, files), add the
   model entry, check the local file's sha256 against the LFS oid at that commit.
3. GPU, through `gpu_run` (`GPU_RUN_MEM=44G` for anything with experts in RAM):
   `python3 lab/lab.py try ... --on endpoint`. Record MemAvailable before and during for `needs`.
4. `make && make check`. Commit with the run evidence file under `lab/runs/`.
5. Push to `fork`, open the PR with the Flint body shape: what changes, launch, layout, needs, gates table,
   why this launch, tuning credit to 0xSero's inference-optimisation skill, checklist.
6. Keep one or two PRs open at a time and merge `main` in before review (Flint needed a regenerate of `dist/` and `plugin/`).

## State (2026-11-24)

- Staging branch `staging-3060` in the clone holds all ten launches (`registry/launches/*rtx-3060-12gb.json`) and
  seven new models plus their builds in `registry/models.json`; `lab.py check` passes. Leave it checked out while the
  queue runs: `lab.py try` writes recipes there. Per-PR branches get cut from `origin/main` afterwards.
- Every local weight file matches its HF LFS sha256 at the pinned commit (`.external/registry-runs/verified.json`).
- Image `server-cuda12-b12627@sha256:f46a7938…` pulled (shares all but ~0.5 GB with b12242).
- Queue: `.external/registry-runs/chain.sh` (one `gpu_run` per launch, waits up to 24 h for the lock; `ONLY=<regex>`
  reruns a subset). Results per run in `.external/registry-runs/<stamp>/<launch id>/` (lab.log, server.log, mem.txt).
- Run 20261124T170512: the Bolt DFlash launch loaded fine, but run_one.sh's health wait broke before the container
  existed (fixed 2026-11-25: it now watches the docker PID). Rerun it after the chain with `ONLY=dflash ./chain.sh`.
- Passed: Bolt E4B nospec 2x64k (77.0 / 3,287 tok/s; PR held for the drafter decision; the registry already takes
  this drafter on an A2000 laptop launch), Heretic 9B 128k (38.8 / 1,114) → PR #560.
- Qwen3.8-27B family: **cannot pass on one 3060.** The lab's speed gate is `MIN_TPS = 15` and a >8 GB card must hold
  128k of KV; at 128k the four variants decode 6.2-9.4 tok/s (pi measured 7.6 in the lab, five other gates passed).
  The other three are in `registry-runs/skip.txt`. Possible later: two cards, or a faster 128k layout.
- Inkling-2-Mini 128k passed on the stock image (25.7 / 60 tok/s) → PR #562. `needs` from GGUF tensor sizes (experts
  are mmapped and page cache was warm, so MemAvailable did not move): RAM experts 10.06 GB (AtomicChat AD-Q4_K: 8.62).
- Inkling uncensored at core 6-15: OOM at load (compute buffer 1608 MiB; the file puts 326 MiB more on the card).
  New launch `…-core6-14-128k-…` (6,940 MiB on the card); the 6-15 file moved to `registry-runs/aside/`.
  `followup.sh` runs `ONLY='dflash|core6-14'` once the first chain is done.
- 3D Coder 128k: five gates pass (62.2 tok/s); context gate failed: thinking ran 24,820 tokens to the end of the
  window on the 106k prompt (prefill itself 1,942 tok/s). New launch `…-q8-0-think16k-128k-…` with
  `--reasoning-budget 16384`; `followup2.sh` runs it after the rerun chain (20261125T055907).
- Bolt DFlash rerun passed (106.9 / 1,912 tok/s vs nospec 77.0 / 3,287). Same recipe filename as nospec, so the
  staging recipe file is now the DFlash one; nospec evidence is still in lab/runs. Awaiting David's pick.
- Inkling uncensored core 6-14 passed (25.1 / 60 tok/s); needs set (11 GB RAM, 16.51 disk, nvme). PR waits for a slot.
- 3D Coder think16k passed (62.3 / 1,911 tok/s). On this run the context answer took 38 tokens, so the cap did not
  fire; the earlier failure was a stochastic loop. Say so in the PR: the cap is a guard, not what passed the gate.
  (run_one.sh now passes args NUL-separated; the first attempt broke on the newline in the budget message.)
- All lab runs are done. Waiting for a PR slot: Inkling uncensored, 3D Coder, Bolt (David's pick of DFlash/nospec).
- 2026-11-30: #560 and #562 merged. Opened #598 (Bolt + DFlash, David's pick), #599 (Inkling uncensored), #600 (3D Coder).
- **Forks can go in as `build` launches** (`image: null`, `build: {repo, commit, dockerfile}`, `setup`, `source`;
  precedent #573, Thotheris/llama.cpp). Batch 2 via this route: Ternary Bonsai 2.5 (PrismML fork, `long` 192k MTP),
  Raon-1-mini (KRAFTON fork, 262k, experts in RAM, DFlash2), SenseNova-Loop-9B (PR #32588 branch, 128k MTP).
  `gen2.py` writes them; `build_images.sh` builds `regbuild/<name>:<commit12>` (sm_86) from fetched checkouts in
  `/mnt/scratch/regbuild-src/`; `chain2.sh` runs the lab after the builds. Pins in `verified2.json` (all OK).
- Not eligible: NariQ (max 112k < 128k floor), Nemotron-Labs-Image (image generator, non-commercial), Inkling DFlash2
  (measured to 64k only). Revisit with the same route: Kintsugi (author's fork bundle), Maxwell (64k only today).
- PR branches live in worktrees `/mnt/scratch/worktrees/registry-<branch>`; `registry-runs/port.py` copies a launch,
  recipe, evidence and models.json entries from staging. Launches with nothing in host RAM carry no `needs`.
- Two Bolt launches: with the DFlash drafter (NVIDIA evaluation licence) and without; submit one after the licence check.

## Order

nemotron-bolt-e4b, qwen35-9b-heretic, qwen38-27b-family (4 PRs), qwen35-3d-coder, then the two Inkling recipes once
the stock-image 128k test passes. Revisit the blocked four when their engines land upstream.
