# Qwen4-35B-A3B promo

A 28 s video, three thread stills in both themes and the launch copy for the
`qwen4-35b-a3b` recipe. Same family as `../../raon-1-mini/promo/` (poster plates, dh card close; the closest subject:
a MoE with experts in RAM, llama.cpp's MoE cache and a drafter), built in Remotion; the scaffolding (`kit.tsx`,
`prep.py`, `xcount.py`, `render.sh`) is copied from the Raon-1-mini promo and adapted.

Only the dark 16:9 cut of the video is rendered (`COMPS=QwDark ./render.sh video`), by the owner's choice. The
light and 9:16 compositions exist and their review frames pass lint, but no video was rendered from them.

## Re-render

```sh
cd qwen4-35b-a3b/promo
./render.sh stills    # data + six stills + lint (seconds)
./render.sh frames    # one frame per plate, each theme and ratio, + lint
./render.sh video     # the four cuts with the music bed (several minutes each, CPU only)
./render.sh           # all of it
python3 -I tools/xcount.py out/post.md   # X-weighted count of each post
```

`render.sh` exits non-zero on a lint error or if prep does not call the set measured. Rendering is CPU only (Chromium
with SwiftShader, `--gl=swangle`, `nice -n 19`, 4 frames at a time; `CONC=` to change). `node_modules` links to
`../../flint/promo/node_modules` (Remotion 4.0.529). `render.sh` sets `TMPDIR` to `/mnt/scratch/tmp/promo-qwen4`
unless it is already set; `/` is nearly full.

Outputs in `out/` (gitignored):
- `qwen4-35b-a3b-{results,flags}-{light,dark}.png` (1600×900), `qwen4-35b-a3b-poster-{light,dark}.png` (1080×1350)
- `qwen4-35b-a3b-video-dark-16x9.mp4` (1920×1080, 60 fps, with music); silent master in `out/video/silent/`.
  `./render.sh video` without `COMPS=` renders all four cuts, `-{light,dark}-{16x9,9x16}`
- `out/frames/`: review frames; `out/copy-filled.md`: `copy.md` with the numbers in; `out/post.md`: the final thread
  with counts, notes on each number's run and batch, alt text and the handle table (the format
  `scripts/launch_kit.py` parses)

## Where the numbers come from

`../promo-data.json` holds the headline numbers from `../RESULTS.md` and `../README.md`, each naming its source.
`tools/prep.py` reads that source and prints a PROBLEM for any mismatch, and the plates and stills then say `DRAFT` instead of
`MEASURED`:

| Value | Checked against |
|---|---|
| decode / prefill, `[value, label, case]` | the `-med` rows of `../runs/ledger.jsonl` (`code-*-med`, `pp-*-med`; 64.4k / 124.5k prefill from the needle rows) |
| needles 64.4k / 124.5k | `../runs/ledger.jsonl` needle rows (`found`, and `prompt_n` must round to the label) |
| codeeval | `../runs/codeeval-q11-code-think.json`, `../runs/codeeval-q11-code-nothink.json` |
| the flags on the flags card | the four flag lines of `../README.md` "Use it", matched word for word and re-wrapped to the card's width; cache size, share, window and draft length must appear in them |
| plate figures: 21.7 GB allocation, 4096-token `--fit` window, 4300 MiB cache of the share runs, 2048 selected tokens, 13.6 KB per token / 13.6 GB, desktop 1.9 GB (`facts` in promo-data.json) | each inside its RESULTS.md sentence (`FACTS` in `tools/prep.py`) |
| guide command does not load, 1M window / 13.6 KB per token, desktop 1.9 GB, no patches, drift / vision / tool calls not measured, drafter ubatch, file sizes | statements matched word for word in RESULTS.md / README.md |

Computed in prep and compared with the rounded figures RESULTS.md / README.md state: the headline 61.4 and the 8k
prefill 458.8 (medians of the three default runs `m11-mtp-n2`, `m11-ctl-b`, `m11-ctl-c`), the run range 59.4–63.3,
speed-ups (1.65×, 1.54×, 1.22×, `nospec` prefill 1.64×), gains (+8%, +24%, +27% decode, each over the better of its two
controls as PLAN.md computes them; drafter prefill −25% against the mean of its two controls) and the first-token time
at 124.5k (124,539 tokens / 431.7 tok/s = 288 s, 4.8 min). Prep also writes them pre-formatted (`f` in
`src/data.json`, rounded half up from the decimal string) so the plates, the stills and the copy print the same digits.

## Plates (`src/Plates.tsx`, timings in `src/timeline.json`)

01 the result (37.2 → 61.4, 1.65×; at 32k 35.7 → 54.9; prefill 8k 376 → 459; median of three runs) · 02 the guide
command (does not load on 12 GB, 21.7 GB allocation; without the `-ot` a 4096 window; stock 37.2; this recipe 61.4
with every expert in RAM and a 3800 MiB cache) · 03 cache misses on the CPU (40.4 uploaded, share 0.50 44.3, 0.95
49.9, 1.0 39.8; +24%) · 04 the MTP drafter (no drafter 49.7, 1 token 62.3, 2 tokens 63.3, 3 tokens 56.3; +27%;
prefill 619 → 463, −25%; nospec 617) · 05 depth (61.4 / 54.9 / 42.5 at empty / 32k / 120k, prefill 459 / 430 / 441 /
432, needles 3/3) · 06 limits (1M window, drafter prefill, the median and its range, 4.8 min first token at 124.5k,
desktop 1.9 GB, drift / vision / tool calls not measured) · 07 run it (serve commands, credits) · dh card.

## Stills (`src/Stills.tsx`)

- **results**: 37.2 → 61.4, 1.65×; at 32k 35.7 → 54.9; 42.5 at 120k; prefill 8k 376 → 459 (617 without the drafter);
  needles, codeeval, the three runs.
- **flags**: expert cache with q8_0 KV 37.4 → 40.3 (+8%), `--moe-cache-cpu-share 0.95` 40.4 → 49.9 (+24%), MTP drafter
  49.7 → 63.3 (+27%); the other share and draft-length readings; the default's full flag list; the drafter's prefill cost.
- **poster**: the headline, the stock / tuned table, depth, needles, codeeval, the two levers, limits.

Type: Hopscotch for titles, Stem 7 for numbers and labels, Tick 35 (32 px, words only) for short descriptions, IBM
Plex Mono for flags. Palette from secret-sauce `tokens.json` (`tools/sauce_palette.py`). The social cards (results,
poster) use sun + cobalt; the flags card is a plate (cobalt + vermilion) with one vermilion mark, the DEFAULT stamp.
One vermilion per plate: 1.65× on 01, the
21.7 GB stamp on 02 (ink on a vermilion field, so a figure with a space in it stays one mark), +24% on 03, +27% on
04, 3/3 on 05, none on 06 and 07. `render.sh` lints results and poster with `--surface social`, flags and the video
frames with `--surface docs`. sauce-lint warns (not an error) that the 240 px 1.65× on plate 01 is two vermilion
regions, because the 1 stands apart from the other digits; it is one number, as on the Raon, Maxwell and Ternary
Bonsai promos.

## Music

Video fits the music: `public/audio/bed.m4a` is the Flint promo's 30 s bed (117.5 BPM, sound ends at 23.86 s), copied
in unchanged from the Raon-1-mini promo, not looped or stretched. No new bed was generated, so the shared GPU was not
used. Plates cut on its bars and half bars (one bar = 2.043 s): seven plates in the 12 bars the earlier promos give
six, at 0, 4.09, 7.15, 11.23, 15.32, 18.38 and 21.45 s (2, 1.5, 2, 2, 1.5, 1.5, 1.5 bars), dh card at 24.51 s. The mux
keeps the video's 28 s, so the last 4 s are the dh card after the bed ends, as in the earlier cuts.

## Credits on screen and in the copy

Qwen team, Alibaba (Qwen4-35B-A3B), Unsloth (the UD-Q4_K_M GGUF, the split table files, the run guide), llama.cpp and
ggml-org (engine), 0xSero's inference-optimisation skill (method). Handles and where each was verified are in
`out/post.md`.
