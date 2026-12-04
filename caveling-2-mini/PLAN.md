# Caveling-2-Mini: experiment log

Model: `caveman-so/caveling-2-mini-GGUF` @ `b95e0fd6` (finetune of Inkling-2-Mini; only the 168 attention tensors differ).
Engine and layout: the base recipe's (`../inkling-2-mini/serve.sh`, stock llama.cpp master f6d944f6d). Port 8111.

| # | When | What | Result |
|---|---|---|---|
| 1 | 2026-12-03 15:47 | Room on the fast drive: two optional Ternary-Bonsai variant files (Q2_0-mtp 7.9 GB, AtomicChat uncensored PTQ1_0 6.0 GB) copied to the 2 TB drive, `cmp` identical, symlinks left | 19 → 32 GB free |
| 2 | 2026-12-03 15:49 | Pinned fetch (`notes/caveling-2-mini-weights.tsv`): NVFP4 GGUF, DSpark drafter Q8_0, mmproj BF16 | see below |
| 3 | 16:14 | BF16-attention file on the base layout, 64k, ub 1024→128 | none load (CUDA OOM); desktop holds 1.8 GB |
| 4 | 16:27 | Core layers 17 / 16–17 to RAM | no gain: compute buffer grows 984 → 1101 → 1648 MiB at ub 256 |
| 5 | 16:39 | BF16 file at 48k / 32k ub 128; 6–16 `--no-op-offload` 64k ub 256 | first two OOM; third loads (busy host: 18.5 tok/s, 69 prefill) |
| 6 | 16:32 | Fetched the official attnQ8 file; moved SenseNova abliterated Q6_K (7.4 GB) and the Ternary-Bonsai local MTP graft (6.2 GB) to the 2 TB drive, `cmp` identical, symlinks left | |
| 7 | 16:47 | attnQ8 on the base layout, 64k, ub 1024→128 | none load |
| 8 | 17:00 | attnQ8 at 48k ub 128 | loads, 11620 MiB |
| 9 | 17:00–19:00 | Token-count A/B against base NVFP4 at effort high and low; code eval; needles 24k/46k | −44% / −17% output tokens, 20/20 both; 8/8; 3/3, 3/3 |
| 10 | 19:11–20:14 | Speed, base control, deep, DSpark n 2/3, image | speed void (host load 5–40); deep skipped (host never idle); drafter and projector OOM |

| 11 | 20:15–21:02 | Speed from an idle start: Caveling ×4, base control, deep | 28.5 tok/s, 130 prefill (base 28.4 / 129.5); 25.0 tok/s after 32k; needles 3/3, 3/3 |
| 12 | 2026-12-04 10:31–10:55 | ubatch at 48k, largest first (`tools/batch-10-ub48k.sh`, `batch-11-ub48k-top.sh`); desktop at 1.83 GB | 1024 and 768 do not load; **512: 355 prefill, 28.4 decode, 11845 MiB**; 384 / 256 / 192 / 128: 282 / 221 / 181 / 128. Deep at 512: 25.1 tok/s after 32k, needles 3/3 at 23.7k and 45.9k. `serve.sh` default is now 48k ub 512; `CAV_PROFILE=roomy` is the base 64k layout |

Open: 64k, the DSpark drafter and image input need the desktop back near 0.95 GB of VRAM.
