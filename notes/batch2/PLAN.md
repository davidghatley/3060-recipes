# Trending batch 2 (started 2026-11-28)

Branch `trending-batch-2` from main 836f5f9. Candidates from `notes/trending-2026-11-28.md`; David approved the batch,
added Raon-1-mini, and asked for Nemotron-Labs-Image-30B-A3B at the front of the queue.

| Order | Folder | Model | Files (manifest `downloads.tsv`) | Engine | Port |
|---|---|---|---|---|---|
| 1 | `nemotron-labs-image/` | nvidia/Nemotron-Labs-Image-30B-A3B (text-to-image, 30B-A3B MoE, NVIDIA non-commercial licence) | AtomicChat Q4_K_M 25.4 GB + NVIDIA tokenizer 2.6 GB | llama.cpp, experts in RAM + MoE cache; decoder in its own env `/mnt/scratch/envs/` | 8107 |
| 2 | `ternary-bonsai-27b/` | prism-ml Ternary-Bonsai-2.5-27B + AtomicChat uncensored | Q2_0-mtp, PTQ1_0-mtp, mmproj Q8_0, uncensored PTQ1_0 + LoRA (27.6 GB) | master (Q2_0), PrismML fork (PTQ1_0) | 8108 |
| 3 | `qwen38-27b-nariq/` | nari-labs Qwen3.8-27B NariQ | 3.0 + 2.5 bpw + mmproj (19.5 GB) | nari-labs fork | 8109 |
| 4 | `raon-1-mini/` | KRAFTON Raon-1-mini 30B-A4B MoE | Q4_K_M + DFlash2 Q8_0 (20.4 GB) | llama.cpp (arch `raon1`; support to check) | 8110 |
| 5 | `inkling-2-mini/` upgrade test | incoai Inkling-2-Mini-DFlash2 drafter | safetensors 1 GB (needs a GGUF conversion) | Inkling build | 8111 |

At most two recipe agents alive at once; GPU work is serial through `gpu_run`. Every agent runs the
inference-optimisation skill end to end and does not commit; the orchestrator checks numbers against `runs/` and commits
per recipe. Promo packages follow each qualified recipe, as in batch 1.

## Storage (2026-11-28)
Moved aside with symlinks at the old paths, to make room on `/mnt/models` (8 GB free → 110 GB):
- to `/mnt/scratch/model-holding/moved-aside-20261128/`: Inkling Q8_0 (KLD reference), 3D-coder spare MTP quants and
  DFlash F16, 3D-coder `kld/`, the nokeepai merged Inkling IQ4_NL (non-default variant). List in its `README.txt`.
- to `/mnt/big2t/model-holding-3060/moved-aside-20261128/`: `qwen38-27b-family/{huihui-abliterated,daisyrose,davidau-heretic}`
  (the family default, pi-adapted, stays on the fast drive). These variants now load from a 5400 rpm disk.
