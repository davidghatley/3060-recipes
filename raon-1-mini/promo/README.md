# Raon-1-mini promo

A 28 s video (16:9 and 9:16, light and dark), three thread stills in both themes and the launch copy for the
`raon-1-mini` recipe. Same family as `../../ternary-bonsai-27b/promo/` and `../../maxwell-v1-flash/promo/` (poster
plates, dh card close), built in Remotion; the scaffolding (`kit.tsx`, `prep.py`, `xcount.py`, `render.sh`) is copied
from the Ternary Bonsai promo and adapted. The expert-cache plate follows Maxwell's, the closest subject (a MoE with
experts in RAM and llama.cpp's MoE cache).

## Re-render

```sh
cd raon-1-mini/promo
./render.sh stills    # data + six stills + lint (seconds)
./render.sh frames    # one frame per plate, each theme and ratio, + lint
./render.sh video     # the four cuts with the music bed (several minutes each, CPU only)
./render.sh           # all of it
python3 -I tools/xcount.py out/post.md   # X-weighted count of each post
```

Rendering is CPU only (Chromium with SwiftShader, `--gl=swangle`, `nice -n 19`, 2 frames at a time so another promo
render can share the box; `CONC=` to change). `node_modules` links to `../../flint/promo/node_modules` (Remotion
4.0.529). `render.sh` sets `TMPDIR` to `/mnt/scratch/tmp/promo-raon` unless it is already set; `/` is nearly full.

Outputs in `out/` (gitignored):
- `raon-1-mini-{results,flags}-{light,dark}.png` (1600×900), `raon-1-mini-poster-{light,dark}.png` (1080×1350)
- `raon-1-mini-video-{light,dark}-{16x9,9x16}.mp4` (60 fps, with music); silent masters in `out/video/silent/`
- `out/frames/`: review frames; `out/copy-filled.md`: `copy.md` with the numbers in; `out/post.md`: the final thread
  with counts, notes on each number's run and batch, alt text and the handle table

## Where the numbers come from

`../promo-data.json` holds the headline numbers from `../RESULTS.md` and `../README.md`, each naming its source.
`tools/prep.py` reads that source and prints a PROBLEM for any mismatch, and the plates then say `DRAFT` instead of
`MEASURED`:

| Value | Checked against |
|---|---|
| decode / prefill, `[value, label, case]` | the `-med` rows of `../runs/ledger.jsonl` (`code-*-med`, `pp-*-med`; 131k / 247k prefill from the needle rows) |
| needles 130.6k / 247.4k | `../runs/ledger.jsonl` needle rows (`found`, and `prompt_n` must round to the label) |
| codeeval | `../runs/codeeval-q08-code-nothink.json`, `../runs/codeeval-q08-code-think.json` |
| busier-host range 58.5–61.2 | the five `m08-ctl-*` rows and `q08-pp32k` (min and max) |
| fork needed, gated repo, 1.1 GB for 262k, 18 min to first token, n 7 reason, drift / Korean / tool calls not measured, drafter ubatch | statements matched word for word in RESULTS.md / README.md |

Speed-ups (1.43×, 1.40×, 1.65×), gains over their controls (+16%, −6%, +85%, +7%, −38%, +14%, +42%) and the first-token
time at 247k (247,357 tokens / 227.8 tok/s = 1,086 s) are computed in prep and compared with the rounded figures
RESULTS.md states. Prep also writes them pre-formatted (`f` in `src/data.json`, rounded half up from the decimal
string) so the plates and the copy print the same digits.

The headline is `m08-r2`, the best run of the default (b08). Five repeats on a busier host read 58.5–61.2; plate 01,
the limits plate, post 1 ("best run") and post 4 say so.

## Plates (`src/Plates.tsx`, timings in `src/timeline.json`)

01 the result (44.0 → 62.7, 1.43×; at 128k 24.7 → 34.6; prefill 8k 497 → 820; best run, busier host 58.5–61.2) · 02
expert cache (stock `--fit` 44.0, 3000 MiB cache 41.2, 5000 MiB 51.1, +16%) · 03 the drafter (card's n 7 51.1 → 31.8,
−38%; n 3 55.0 → 62.7, +14%; at 128k 24.4 → 34.6, +42%) · 04 the window (62.7 / 34.6 / 24.5 at empty / 128k / 245k,
prefill 820 / 655 / 353 / 228, needles 3/3) · 05 limits (fork needed, gated repo, 18 min first token at 247k, best run,
drift vs BF16, Korean and tool calls not measured) · 06 run it (serve commands, credits) · dh card. `src/Stills.tsx`
builds the stills from the same data.

Type: Hopscotch for titles and the name on the dh card, Stem 7 for numbers and labels, Tick 35 (32 px, words only)
for short descriptions, IBM Plex Mono for flags and commands. Palette from secret-sauce `tokens.json`
(`tools/sauce_palette.py`). One vermilion per plate: 1.43× on 01, +16% on 02, −38% on 03, 3/3 on 04, none on 05 and
06, the DEFAULT stamp on the flags card; the social cards (results, poster) use sun + cobalt. sauce-lint flags the
240 px 1.43× on plate 01 as three vermilion regions (the digits stand apart); it is one number, as on the Maxwell and
Ternary Bonsai promos.

## Music

Video fits the music: `public/audio/bed.m4a` is the Flint promo's 30 s bed (117.5 BPM, sound ends at 23.86 s), copied
in unchanged from the Ternary Bonsai promo, not looped or stretched. Plates cut on its bars (one bar = 2.043 s: 0,
4.09, 8.17, 12.26, 16.34, 20.43, dh card at 24.51); the mux keeps the video's 28 s, so the last 4 s are the dh card
after the bed ends, as in the earlier cuts. No new bed was generated, so the shared GPU was not used.

## Credits on screen

KRAFTON (Raon-1-mini, the GGUF, the DFlash2 drafter, the llama.cpp fork), z-lab (DFlash, the draft method), llama.cpp
and ggml-org (engine), 0xSero's inference-optimisation skill (method).
